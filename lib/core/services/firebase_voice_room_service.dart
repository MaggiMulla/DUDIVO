import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/voice_room.dart';
import '../models/voice_room_speak_request.dart';
import '../models/voice_room_membership.dart';

/// Firebase-backed persistence layer for DUDIVO Voice Rooms.
///
/// This service intentionally exposes a small, stable API consumed by
/// [VoiceRoomService]. All Voice Room state is stored under:
///
/// voiceRooms/{roomId}
/// voiceRooms/{roomId}/participants/{userId}
/// voiceRooms/{roomId}/messages/{messageId}
/// voiceRooms/{roomId}/requests/{requestId}
class FirebaseVoiceRoomService {
  FirebaseVoiceRoomService._();

  static final FirebaseVoiceRoomService instance = FirebaseVoiceRoomService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference get _roomsRef => _database.ref('voiceRooms');

  // Lifecycle methods retained for compatibility.
  // VoiceRoomService owns the actual global room subscription.
  Future<void> start() async {}

  Future<void> dispose() async {}

  Stream<List<VoiceRoom>> liveRoomsStream() {
    return _roomsRef.onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <VoiceRoom>[];
      }

      final rooms = <VoiceRoom>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          final data = Map<String, dynamic>.from(entry.value as Map);

          try {
            final room = _roomFromMap(entry.key.toString(), data);

            if (room.status == VoiceRoomStatus.live) {
              rooms.add(room);
            }
          } catch (_) {
            // Ignore malformed legacy room records.
          }
        }
      }

      rooms.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return rooms;
    });
  }

  Future<void> createRoom(
    VoiceRoom room, [
    List<VoiceRoomParticipant>? initialParticipants,
  ]) async {
    final roomRef = _roomsRef.child(room.id);
    final data = _roomToMap(room);
    final participants = initialParticipants ?? <VoiceRoomParticipant>[];

    if (participants.isNotEmpty) {
      data['participants'] = {
        for (final participant in participants)
          participant.userId: _participantToMap(participant),
      };
    }

    final result = await roomRef.runTransaction((currentData) {
      if (currentData != null) {
        // A previous attempt may have committed while its confirmation
        // was lost. Treat the same creation as an idempotent retry.
        if (currentData is Map &&
            currentData['id']?.toString() == room.id &&
            currentData['hostId']?.toString() == room.hostId &&
            currentData['createdAt'] == room.createdAt.millisecondsSinceEpoch) {
          return Transaction.success(currentData);
        }

        // Never overwrite a different room occupying this ID.
        return Transaction.abort();
      }

      return Transaction.success(data);
    });

    if (!result.committed) {
      throw StateError('Voice Room ID already exists: ${room.id}');
    }
  }

  Future<void> updateRoom(VoiceRoom room) async {
    await _roomsRef.child(room.id).update(_roomToMap(room));
  }

  Future<void> updateRoomCounts({
    required String roomId,
    required List<String> speakerIds,
    required List<String> listenerIds,
    required List<String> coHostIds,
    required List<String> coOwnerIds,
    required List<String> callModIds,
  }) async {
    await _roomsRef.child(roomId).update({
      'speakerIds': speakerIds,
      'listenerIds': listenerIds,
      'coHostIds': coHostIds,
      'coOwnerIds': coOwnerIds,
      'callModIds': callModIds,
    });
  }

  Future<void> updateRoomSlowChat({
    required String roomId,
    required bool enabled,
  }) async {
    await _roomsRef.child(roomId).update({'slowChatEnabled': enabled});
  }

  Future<void> updateRoomDetails({
    required String roomId,
    String? title,
    String? description,
    bool? isPrivate,
  }) async {
    final updates = <String, dynamic>{};

    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (isPrivate != null) updates['isPrivate'] = isPrivate;

    if (updates.isNotEmpty) {
      await _roomsRef.child(roomId).update(updates);
    }
  }

  Future<void> updateRoomHost({
    required String roomId,
    required String hostId,
    required String hostName,
  }) async {
    await _roomsRef.child(roomId).update({
      'hostId': hostId,
      'hostName': hostName,
    });
  }

  Future<void> upsertParticipant(
    String roomId,
    VoiceRoomParticipant participant,
  ) async {
    await _roomsRef
        .child(roomId)
        .child('participants')
        .child(participant.userId)
        .set(_participantToMap(participant));
  }

  // ================================================================
  // Phase 5 — Batch 7B
  // Moderation-safe participant enforcement
  // ================================================================

  /// Removes a participant from Firebase when permanent Voice Room moderation
  /// requires immediate session enforcement.
  Future<void> enforceParticipantRemoval({
    required String roomId,
    required String userId,
  }) async {
    await removeParticipant(roomId, userId);
  }

  Future<void> removeParticipant(String roomId, String userId) async {
    await _roomsRef.child(roomId).child('participants').child(userId).remove();
  }

  Future<void> endRoom(String roomId) async {
    await _roomsRef.child(roomId).update({
      'status': VoiceRoomStatus.ended.name,
      'endedAt': ServerValue.timestamp,
    });
  }

  Stream<List<VoiceRoomParticipant>> participantsStream(String roomId) {
    return _roomsRef.child(roomId).child('participants').onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <VoiceRoomParticipant>[];
      }

      final participants = <VoiceRoomParticipant>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          try {
            participants.add(
              _participantFromMap(
                entry.key.toString(),
                Map<String, dynamic>.from(entry.value as Map),
              ),
            );
          } catch (_) {}
        }
      }

      participants.sort((a, b) => a.joinedAt.compareTo(b.joinedAt));
      return participants;
    });
  }

  Future<void> addMessage(VoiceRoomChatMessage message) async {
    await _roomsRef
        .child(message.roomId)
        .child('messages')
        .child(message.id)
        .set(_messageToMap(message));
  }

  Stream<List<VoiceRoomChatMessage>> messagesStream(String roomId) {
    return _roomsRef.child(roomId).child('messages').onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <VoiceRoomChatMessage>[];
      }

      final messages = <VoiceRoomChatMessage>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          try {
            messages.add(
              _messageFromMap(
                entry.key.toString(),
                roomId,
                Map<String, dynamic>.from(entry.value as Map),
              ),
            );
          } catch (_) {}
        }
      }

      messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return messages;
    });
  }

  Future<void> addSpeakRequest(VoiceRoomSpeakRequest request) async {
    await _roomsRef
        .child(request.roomId)
        .child('requests')
        .child(request.id)
        .set(_requestToMap(request));
  }

  Future<void> updateSpeakRequest(VoiceRoomSpeakRequest request) async {
    await _roomsRef
        .child(request.roomId)
        .child('requests')
        .child(request.id)
        .update(_requestToMap(request));
  }

  Stream<List<VoiceRoomSpeakRequest>> requestsStream(String roomId) {
    return _roomsRef.child(roomId).child('requests').onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <VoiceRoomSpeakRequest>[];
      }

      final requests = <VoiceRoomSpeakRequest>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          try {
            requests.add(
              _requestFromMap(
                entry.key.toString(),
                roomId,
                Map<String, dynamic>.from(entry.value as Map),
              ),
            );
          } catch (_) {}
        }
      }

      requests.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return requests;
    });
  }

  // ================================================================
  // VOICE ROOM SERVICE COMPATIBILITY API
  // ================================================================
  //
  // These methods intentionally provide the API consumed by
  // VoiceRoomService. The aliases keep Firebase implementation details
  // isolated from the rest of the DUDIVO Voice Room system.

  Future<void> stop() async {}

  Stream<List<VoiceRoom>> watchLiveRooms() => liveRoomsStream();

  Stream<List<VoiceRoomParticipant>> watchParticipants(String roomId) =>
      participantsStream(roomId);

  Stream<List<VoiceRoomChatMessage>> watchMessages(String roomId) =>
      messagesStream(roomId);

  Stream<List<VoiceRoomSpeakRequest>> watchSpeakRequests(String roomId) =>
      requestsStream(roomId);

  Stream<VoiceRoom?> watchRoom(String roomId) {
    return _roomsRef.child(roomId).onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw == null) {
        return null;
      }

      if (raw is! Map) {
        throw const FormatException('Invalid Voice Room snapshot.');
      }

      return _roomFromMap(roomId, Map<String, dynamic>.from(raw));
    });
  }

  Future<VoiceRoom?> fetchRoom(String roomId) async {
    final snapshot = await _roomsRef.child(roomId).get();
    final raw = snapshot.value;

    if (raw is! Map) {
      return null;
    }

    try {
      return _roomFromMap(roomId, Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> joinParticipant({
    required String roomId,
    required VoiceRoomParticipant participant,
  }) => upsertParticipant(roomId, participant);

  Future<void> leaveParticipant({
    required String roomId,
    required String userId,
  }) => removeParticipant(roomId, userId);

  Future<void> updateParticipant({
    required String roomId,
    required VoiceRoomParticipant participant,
  }) => upsertParticipant(roomId, participant);

  Future<void> setParticipantRole({
    required String roomId,
    required String userId,
    required VoiceRoomRole role,
    bool? muted,
    bool handRaised = false,
  }) async {
    final updates = <String, dynamic>{
      'role': role.name,
      'handRaised': handRaised,
    };

    if (muted != null) {
      updates['muted'] = muted;
    } else if (role == VoiceRoomRole.listener) {
      updates['muted'] = true;
    }

    await _roomsRef
        .child(roomId)
        .child('participants')
        .child(userId)
        .update(updates);
  }

  Future<void> setMuted({
    required String roomId,
    required String userId,
    required bool muted,
  }) async {
    await _roomsRef
        .child(roomId)
        .child('participants')
        .child(userId)
        .child('muted')
        .set(muted);
  }

  Future<void> setHandRaised({
    required String roomId,
    required String userId,
    required bool handRaised,
  }) async {
    await _roomsRef
        .child(roomId)
        .child('participants')
        .child(userId)
        .child('handRaised')
        .set(handRaised);
  }

  Future<void> createSpeakRequest(VoiceRoomSpeakRequest request) =>
      addSpeakRequest(request);

  Future<void> sendMessage(VoiceRoomChatMessage message) => addMessage(message);

  Future<void> updateMessage(VoiceRoomChatMessage message) async {
    await _roomsRef
        .child(message.roomId)
        .child('messages')
        .child(message.id)
        .update(_messageToMap(message));
  }

  Future<void> toggleReaction({
    required String roomId,
    required String messageId,
    required String userId,
    required String emoji,
  }) async {
    final reactionsRef = _roomsRef
        .child(roomId)
        .child('messages')
        .child(messageId)
        .child('reactions');

    await reactionsRef.runTransaction((currentData) {
      final reactions = currentData is Map
          ? Map<String, dynamic>.from(currentData)
          : <String, dynamic>{};

      final rawUsers = reactions[emoji];
      final users = rawUsers is List
          ? rawUsers.whereType<String>().toList()
          : <String>[];

      if (users.contains(userId)) {
        users.removeWhere((id) => id == userId);
      } else {
        users.add(userId);
      }

      if (users.isEmpty) {
        reactions.remove(emoji);
      } else {
        reactions[emoji] = users;
      }

      return Transaction.success(reactions.isEmpty ? null : reactions);
    });
  }

  Future<void> closeRoom(String roomId) => endRoom(roomId);

  // ================================================================
  // CIRCLE MEMBERSHIP API
  // ================================================================

  Stream<List<VoiceRoomMembership>> membershipsStream(String roomId) {
    return _roomsRef.child(roomId).child('members').onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <VoiceRoomMembership>[];
      }

      final memberships = <VoiceRoomMembership>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          try {
            memberships.add(
              _membershipFromMap(
                roomId,
                entry.key.toString(),
                Map<String, dynamic>.from(entry.value as Map),
              ),
            );
          } catch (_) {
            // Ignore malformed membership records.
          }
        }
      }

      memberships.sort((a, b) => b.lastActiveAt.compareTo(a.lastActiveAt));

      return memberships;
    });
  }

  Stream<List<VoiceRoomMembership>> watchMemberships(String roomId) =>
      membershipsStream(roomId);

  Stream<VoiceRoomMembership?> watchMembership(String roomId, String userId) {
    return _roomsRef.child(roomId).child('members').child(userId).onValue.map((
      event,
    ) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return null;
      }

      try {
        return _membershipFromMap(
          roomId,
          userId,
          Map<String, dynamic>.from(raw),
        );
      } catch (_) {
        return null;
      }
    });
  }

  Future<VoiceRoomMembership?> fetchMembership(
    String roomId,
    String userId,
  ) async {
    final snapshot = await _roomsRef
        .child(roomId)
        .child('members')
        .child(userId)
        .get();

    final raw = snapshot.value;

    if (raw is! Map) {
      return null;
    }

    try {
      return _membershipFromMap(roomId, userId, Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> upsertMembership(VoiceRoomMembership membership) async {
    await _roomsRef
        .child(membership.roomId)
        .child('members')
        .child(membership.userId)
        .set(_membershipToMap(membership));
  }

  Future<void> updateMembership(VoiceRoomMembership membership) async {
    await _roomsRef
        .child(membership.roomId)
        .child('members')
        .child(membership.userId)
        .update(_membershipToMap(membership));
  }

  Future<void> removeMembership({
    required String roomId,
    required String userId,
  }) async {
    await _roomsRef.child(roomId).child('members').child(userId).remove();
  }

  // Legacy aliases used by earlier Voice Room code.
  Stream<List<VoiceRoom>> get liveRooms => liveRoomsStream();

  Stream<List<VoiceRoomParticipant>> participants(String roomId) =>
      participantsStream(roomId);

  Stream<List<VoiceRoomChatMessage>> messages(String roomId) =>
      messagesStream(roomId);

  Stream<List<VoiceRoomSpeakRequest>> speakRequests(String roomId) =>
      requestsStream(roomId);

  Map<String, dynamic> _membershipToMap(VoiceRoomMembership membership) {
    return {
      'roomId': membership.roomId,
      'userId': membership.userId,
      'userName': membership.userName,
      'level': membership.level.name,
      'explicitlyBelongs': membership.isMember,
      'connectedAt': membership.connectedAt.millisecondsSinceEpoch,
      'lastActiveAt': membership.lastActiveAt.millisecondsSinceEpoch,
      'visits': membership.visits,
      'sessionsJoined': membership.sessionsJoined,
      'messagesSent': membership.messagesSent,
      'speakingSessions': membership.speakingSessions,
      'claimedAt': membership.claimedAt?.millisecondsSinceEpoch,
      'showClaimedDate': membership.showClaimedDate,
      'story': membership.story.map((item) => item.toMap()).toList(),
    };
  }

  VoiceRoomMembership _membershipFromMap(
    String roomId,
    String userId,
    Map<String, dynamic> data,
  ) {
    final story = <VoiceRoomMembershipMilestone>[];
    final rawStory = data['story'];

    if (rawStory is List) {
      for (final item in rawStory) {
        if (item is Map) {
          story.add(
            VoiceRoomMembershipMilestone.fromMap(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }

    return VoiceRoomMembership(
      roomId: data['roomId']?.toString() ?? roomId,
      userId: data['userId']?.toString() ?? userId,
      userName: data['userName']?.toString() ?? 'DUDIE',
      level: _membershipLevel(data['level']),
      connectedAt: _date(data['connectedAt']),
      lastActiveAt: _date(data['lastActiveAt']),
      visits: _intValue(data['visits']),
      sessionsJoined: _intValue(data['sessionsJoined']),
      messagesSent: _intValue(data['messagesSent']),
      speakingSessions: _intValue(data['speakingSessions']),
      claimedAt: data['claimedAt'] == null ? null : _date(data['claimedAt']),
      showClaimedDate: data['showClaimedDate'] != false,
      story: story,
    );
  }

  VoiceRoomMembershipLevel _membershipLevel(dynamic value) {
    final name = value?.toString();

    for (final level in VoiceRoomMembershipLevel.values) {
      if (level.name == name) {
        return level;
      }
    }

    // Legacy compatibility.
    if (name == 'core') {
      return VoiceRoomMembershipLevel.regular;
    }

    if (name == 'member') {
      return VoiceRoomMembershipLevel.member;
    }

    return VoiceRoomMembershipLevel.familiar;
  }

  int _intValue(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> _roomToMap(VoiceRoom room) {
    return {
      'id': room.id,
      'title': room.title,
      'description': room.description,
      'hostId': room.hostId,
      'hostName': room.hostName,
      'topic': room.topic,
      'isPrivate': room.isPrivate,
      'slowChatEnabled': room.slowChatEnabled,
      'status': room.status.name,
      'createdAt': room.createdAt.millisecondsSinceEpoch,
      'speakerIds': room.speakerIds,
      'listenerIds': room.listenerIds,
      'coHostIds': room.coHostIds,
      'coOwnerIds': room.coOwnerIds,
      'callModIds': room.callModIds,
    };
  }

  VoiceRoom _roomFromMap(String roomId, Map<String, dynamic> data) {
    return VoiceRoom(
      id: data['id']?.toString() ?? roomId,
      title: data['title']?.toString() ?? '',
      description: data['description']?.toString() ?? '',
      hostId: data['hostId']?.toString() ?? '',
      hostName: data['hostName']?.toString() ?? '',
      topic: data['topic']?.toString(),
      isPrivate: data['isPrivate'] == true,
      slowChatEnabled: data['slowChatEnabled'] == true,
      status: _roomStatus(data['status']),
      createdAt: _date(data['createdAt']),
      speakerIds: _stringList(data['speakerIds']),
      listenerIds: _stringList(data['listenerIds']),
      coHostIds: _stringList(data['coHostIds']),
      coOwnerIds: _stringList(data['coOwnerIds']),
      callModIds: _stringList(data['callModIds']),
    );
  }

  Map<String, dynamic> _participantToMap(VoiceRoomParticipant participant) {
    return {
      'userId': participant.userId,
      'name': participant.name,
      'role': participant.role.name,
      'muted': participant.muted,
      'handRaised': participant.handRaised,
      'joinedAt': participant.joinedAt.millisecondsSinceEpoch,
    };
  }

  VoiceRoomParticipant _participantFromMap(
    String userId,
    Map<String, dynamic> data,
  ) {
    return VoiceRoomParticipant(
      userId: data['userId']?.toString() ?? userId,
      name: data['name']?.toString() ?? 'DUDIE',
      role: _role(data['role']),
      muted: data['muted'] != false,
      handRaised: data['handRaised'] == true,
      joinedAt: _date(data['joinedAt']),
    );
  }

  Map<String, dynamic> _messageToMap(VoiceRoomChatMessage message) {
    return {
      'id': message.id,
      'roomId': message.roomId,
      'userId': message.userId,
      'userName': message.userName,
      'text': message.text,
      'createdAt': message.createdAt.millisecondsSinceEpoch,
      'reactions': message.reactions,
    };
  }

  VoiceRoomChatMessage _messageFromMap(
    String messageId,
    String roomId,
    Map<String, dynamic> data,
  ) {
    final reactions = <String, List<String>>{};
    final rawReactions = data['reactions'];

    if (rawReactions is Map) {
      for (final entry in rawReactions.entries) {
        reactions[entry.key.toString()] = _stringList(entry.value);
      }
    }

    return VoiceRoomChatMessage(
      id: data['id']?.toString() ?? messageId,
      roomId: data['roomId']?.toString() ?? roomId,
      userId: data['userId']?.toString() ?? '',
      userName: data['userName']?.toString() ?? 'DUDIE',
      text: data['text']?.toString() ?? '',
      createdAt: _date(data['createdAt']),
      reactions: reactions,
    );
  }

  Map<String, dynamic> _requestToMap(VoiceRoomSpeakRequest request) {
    return {
      'id': request.id,
      'roomId': request.roomId,
      'userId': request.userId,
      'userName': request.userName,
      'createdAt': request.createdAt.millisecondsSinceEpoch,
      'status': request.status.name,
    };
  }

  VoiceRoomSpeakRequest _requestFromMap(
    String requestId,
    String roomId,
    Map<String, dynamic> data,
  ) {
    return VoiceRoomSpeakRequest(
      id: data['id']?.toString() ?? requestId,
      roomId: data['roomId']?.toString() ?? roomId,
      userId: data['userId']?.toString() ?? '',
      userName: data['userName']?.toString() ?? 'DUDIE',
      createdAt: _date(data['createdAt']),
      status: _requestStatus(data['status']),
    );
  }

  VoiceRoomStatus _roomStatus(dynamic value) {
    final name = value?.toString();

    for (final status in VoiceRoomStatus.values) {
      if (status.name == name) return status;
    }

    return VoiceRoomStatus.live;
  }

  VoiceRoomRole _role(dynamic value) {
    final name = value?.toString();

    for (final role in VoiceRoomRole.values) {
      if (role.name == name) return role;
    }

    return VoiceRoomRole.listener;
  }

  VoiceRoomSpeakRequestStatus _requestStatus(dynamic value) {
    final name = value?.toString();

    for (final status in VoiceRoomSpeakRequestStatus.values) {
      if (status.name == name) return status;
    }

    return VoiceRoomSpeakRequestStatus.pending;
  }

  DateTime _date(dynamic value) {
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }

    return DateTime.now();
  }

  List<String> _stringList(dynamic value) {
    if (value is List) {
      return value.map((item) => item.toString()).toList();
    }

    if (value is Map) {
      return value.values.map((item) => item.toString()).toList();
    }

    return <String>[];
  }
}
