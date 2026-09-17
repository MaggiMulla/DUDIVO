import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/voice_room.dart';
import '../models/voice_room_speak_request.dart';
import '../models/circle_membership.dart';
import '../models/circle_membership_request.dart';

/// Firebase-backed persistence layer for DUDIVO Circles.
///
/// This service intentionally exposes a small, stable API consumed by
/// [VoiceRoomService]. All Circle state is stored under:
///
/// voiceRooms/{roomId}
/// voiceRooms/{roomId}/participants/{userId}
/// voiceRooms/{roomId}/messages/{messageId}
/// voiceRooms/{roomId}/requests/{requestId}
class FirebaseVoiceRoomService {
  StreamSubscription<dynamic>? _liveRoomsSubscription;

  FirebaseVoiceRoomService._();

  static final FirebaseVoiceRoomService instance = FirebaseVoiceRoomService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference get _roomsRef => _database.ref('voiceRooms');

  Future<void> start() async {
    await _liveRoomsSubscription?.cancel();

    _liveRoomsSubscription = liveRoomsStream().listen(
      (_) {},
      onError: (_, _) {},
    );
  }

  Future<void> dispose() async {
    await _liveRoomsSubscription?.cancel();
    _liveRoomsSubscription = null;
  }

  Stream<List<VoiceRoom>> allRoomsStream() {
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

            rooms.add(room);
          } catch (_) {
            // Ignore malformed legacy room records.
          }
        }
      }

      rooms.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return rooms;
    });
  }

  Stream<List<VoiceRoom>> liveRoomsStream() {
    return allRoomsStream().map(
      (rooms) => rooms
          .where((room) => room.status == VoiceRoomStatus.live)
          .toList(growable: false),
    );
  }

  Future<void> createRoom(
    VoiceRoom room, [
    List<VoiceRoomParticipant>? initialParticipants,
  ]) async {
    final roomRef = _roomsRef.child(room.id);

    await roomRef.set(_roomToMap(room));

    final participants = initialParticipants ?? <VoiceRoomParticipant>[];

    if (participants.isNotEmpty) {
      final updates = <String, dynamic>{};

      for (final participant in participants) {
        updates['participants/${participant.userId}'] = _participantToMap(
          participant,
        );
      }

      await roomRef.update(updates);
    }
  }

  Future<void> updateRoom(VoiceRoom room) async {
    await _roomsRef.child(room.id).update(_roomToMap(room));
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

  /// Removes a participant from Firebase when permanent Circle moderation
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
  // isolated from the rest of the DUDIVO Circle system.

  Future<void> stop() async {
    await _liveRoomsSubscription?.cancel();
    _liveRoomsSubscription = null;
  }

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

      if (raw is! Map) {
        return null;
      }

      try {
        return _roomFromMap(roomId, Map<String, dynamic>.from(raw));
      } catch (_) {
        return null;
      }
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
  }) async {
    final participant = await _fetchParticipant(roomId, userId);

    if (participant == null) {
      return;
    }

    await updateParticipant(
      roomId: roomId,
      participant: participant.copyWith(
        role: role,
        handRaised: role == VoiceRoomRole.listener
            ? participant.handRaised
            : false,
        muted: role == VoiceRoomRole.listener ? true : participant.muted,
      ),
    );
  }

  Future<void> setMuted({
    required String roomId,
    required String userId,
    required bool muted,
  }) async {
    final participant = await _fetchParticipant(roomId, userId);

    if (participant == null) {
      return;
    }

    await updateParticipant(
      roomId: roomId,
      participant: participant.copyWith(muted: muted),
    );
  }

  Future<void> setHandRaised({
    required String roomId,
    required String userId,
    required bool handRaised,
  }) async {
    final participant = await _fetchParticipant(roomId, userId);

    if (participant == null) {
      return;
    }

    await updateParticipant(
      roomId: roomId,
      participant: participant.copyWith(handRaised: handRaised),
    );
  }

  Future<VoiceRoomParticipant?> _fetchParticipant(
    String roomId,
    String userId,
  ) async {
    final snapshot = await _roomsRef
        .child(roomId)
        .child('participants')
        .child(userId)
        .get();

    final raw = snapshot.value;

    if (raw is! Map) {
      return null;
    }

    try {
      return _participantFromMap(userId, Map<String, dynamic>.from(raw));
    } catch (_) {
      return null;
    }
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
    final messageRef = _roomsRef
        .child(roomId)
        .child('messages')
        .child(messageId);

    final snapshot = await messageRef.get();

    if (snapshot.value is! Map) {
      return;
    }

    final message = _messageFromMap(
      messageId,
      roomId,
      Map<String, dynamic>.from(snapshot.value as Map),
    );

    final reactions = <String, List<String>>{};

    for (final entry in message.reactions.entries) {
      reactions[entry.key] = List<String>.from(entry.value);
    }

    final users = List<String>.from(reactions[emoji] ?? const []);

    if (users.contains(userId)) {
      users.remove(userId);
    } else {
      users.add(userId);
    }

    if (users.isEmpty) {
      reactions.remove(emoji);
    } else {
      reactions[emoji] = users;
    }

    await updateMessage(message.copyWith(reactions: reactions));
  }

  Future<void> closeRoom(String roomId) => endRoom(roomId);

  // ================================================================
  // PUBLIC CIRCLE MEMBERSHIP REQUESTS / INVITATIONS
  // ================================================================

  Stream<List<CircleMembershipRequest>> membershipRequestsStream(
    String roomId,
  ) {
    return _roomsRef.child(roomId).child('membershipRequests').onValue.map((
      event,
    ) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <CircleMembershipRequest>[];
      }

      final requests = <CircleMembershipRequest>[];

      for (final entry in raw.entries) {
        if (entry.value is Map) {
          try {
            requests.add(
              CircleMembershipRequest.fromMap(
                Map<dynamic, dynamic>.from(entry.value as Map),
              ),
            );
          } catch (_) {}
        }
      }

      requests.sort((a, b) => a.createdAt.compareTo(b.createdAt));

      return requests;
    });
  }

  Future<void> upsertMembershipRequest(CircleMembershipRequest request) async {
    await _roomsRef
        .child(request.roomId)
        .child('membershipRequests')
        .child(request.userId)
        .set(request.toMap());
  }

  Future<void> updateMembershipRequest(CircleMembershipRequest request) async {
    await _roomsRef
        .child(request.roomId)
        .child('membershipRequests')
        .child(request.userId)
        .update(request.toMap());
  }

  Future<void> setMembershipInvitation({
    required String roomId,
    required String userId,
    required String invitedById,
  }) async {
    await _roomsRef
        .child(roomId)
        .child('membershipInvitations')
        .child(userId)
        .set({
          'userId': userId,
          'invitedById': invitedById,
          'createdAt': ServerValue.timestamp,
        });
  }

  Future<void> removeMembershipInvitation({
    required String roomId,
    required String userId,
  }) async {
    await _roomsRef
        .child(roomId)
        .child('membershipInvitations')
        .child(userId)
        .remove();
  }

  // ================================================================
  // CIRCLE MEMBERSHIP API
  // ================================================================

  Stream<List<CircleMembership>> membershipsStream(String roomId) {
    return _roomsRef.child(roomId).child('members').onValue.map((event) {
      final raw = event.snapshot.value;

      if (raw is! Map) {
        return <CircleMembership>[];
      }

      final memberships = <CircleMembership>[];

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

  Stream<List<CircleMembership>> watchMemberships(String roomId) =>
      membershipsStream(roomId);

  Stream<CircleMembership?> watchMembership(String roomId, String userId) {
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

  Future<CircleMembership?> fetchMembership(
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

  Future<void> upsertMembership(CircleMembership membership) async {
    await _roomsRef
        .child(membership.roomId)
        .child('members')
        .child(membership.userId)
        .set(_membershipToMap(membership));
  }

  Future<void> updateMembership(CircleMembership membership) async {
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

  // Legacy aliases used by earlier Circle code.
  Stream<List<VoiceRoom>> get liveRooms => liveRoomsStream();

  Stream<List<VoiceRoomParticipant>> participants(String roomId) =>
      participantsStream(roomId);

  Stream<List<VoiceRoomChatMessage>> messages(String roomId) =>
      messagesStream(roomId);

  Stream<List<VoiceRoomSpeakRequest>> speakRequests(String roomId) =>
      requestsStream(roomId);

  Map<String, dynamic> _membershipToMap(CircleMembership membership) {
    return {
      'roomId': membership.roomId,
      'userId': membership.userId,
      'userName': membership.userName,
      'level': membership.level.name,
      'explicitlyBelongs': membership.isMember,
      'connectedAt': membership.connectedAt.millisecondsSinceEpoch,
      'lastActiveAt': membership.lastActiveAt.millisecondsSinceEpoch,
      'sessionsJoined': membership.sessionsJoined,
      'messagesSent': membership.messagesSent,
      'speakingSessions': membership.speakingSessions,
    };
  }

  CircleMembership _membershipFromMap(
    String roomId,
    String userId,
    Map<String, dynamic> data,
  ) {
    return CircleMembership(
      roomId: data['roomId']?.toString() ?? roomId,
      userId: data['userId']?.toString() ?? userId,
      userName: data['userName']?.toString() ?? 'DUDIE',
      level: _membershipLevel(data['level']),
      connectedAt: _date(data['connectedAt']),
      lastActiveAt: _date(data['lastActiveAt']),
      sessionsJoined: _intValue(data['sessionsJoined']),
      messagesSent: _intValue(data['messagesSent']),
      speakingSessions: _intValue(data['speakingSessions']),
    );
  }

  CircleMembershipLevel _membershipLevel(dynamic value) {
    final name = value?.toString();

    for (final level in CircleMembershipLevel.values) {
      if (level.name == name) {
        return level;
      }
    }

    // Legacy compatibility.
    if (name == 'core') {
      return CircleMembershipLevel.regular;
    }

    if (name == 'member') {
      return CircleMembershipLevel.member;
    }

    return CircleMembershipLevel.familiar;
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
