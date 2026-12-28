import 'dart:async';
import 'dart:developer' as developer;
import '../models/voice_room_membership.dart';
import '../models/voice_room.dart';
import '../models/voice_room_speak_request.dart';
import 'firebase_voice_room_service.dart';
import '../models/pulse_item.dart';
import 'pulse_service.dart';
import 'voice_room_batch5_runtime.dart';
import 'voice_room_safety_runtime.dart';
import '../models/voice_room_governance.dart';
import 'voice_room_governance_service.dart';

String formatVoiceRoomJoinTime(DateTime joinedAt, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final difference = current.difference(joinedAt);

  if (difference.isNegative || difference.inMinutes < 1) {
    return 'Joined just now';
  }

  if (difference.inMinutes < 60) {
    final minutes = difference.inMinutes;
    return 'Joined $minutes ${minutes == 1 ? 'minute' : 'minutes'} ago';
  }

  if (difference.inHours < 24) {
    final hours = difference.inHours;
    return 'Joined $hours ${hours == 1 ? 'hour' : 'hours'} ago';
  }

  if (difference.inDays == 1) {
    return 'Joined yesterday';
  }

  final day = joinedAt.day.toString().padLeft(2, '0');
  final month = joinedAt.month.toString().padLeft(2, '0');
  final year = (joinedAt.year % 100).toString().padLeft(2, '0');

  return 'Joined $day/$month/$year';
}

/// Main Voice Room state engine.
///
/// Existing UI remains compatible with the synchronous API while Firebase
/// operations are mirrored asynchronously in the background.
///
/// Local state is immediately updated for responsive UI, then synchronised
/// with Firebase RTDB so users on other devices receive the same state.

class VoiceRoomService {
  /// Compatibility alias used by profile/home UI.
  List<VoiceRoom> get allRooms {
    _ensureStarted();
    return List.unmodifiable(_rooms);
  }

  /// Explicit session exit hook retained for existing callers.
  Future<void> exitLiveVoiceRoomSession({
    String? roomId,
    String? userId,
  }) async {
    if (roomId == null || userId == null) return;
    final room = find(roomId);
    if (room == null) return;
    if (room.hostId == userId) {
      // Leaving the screen is not the same as ending a persistent V.R.
      // The owner remains attached to the room until they explicitly end it.
      return;
    }
    leave(roomId: roomId, userId: userId);
  }

  VoiceRoomService._();

  static final VoiceRoomService instance = VoiceRoomService._();

  final FirebaseVoiceRoomService _firebase = FirebaseVoiceRoomService.instance;

  final List<VoiceRoom> _rooms = [];

  // Rooms awaiting their initial Firebase transaction must not be removed
  // by an earlier or overlapping live-room stream snapshot.
  final Set<String> _pendingRoomCreations = <String>{};

  final Map<String, List<VoiceRoomParticipant>> _participants = {};

  final Map<String, List<VoiceRoomChatMessage>> _messages = {};

  final Map<String, List<VoiceRoomSpeakRequest>> _requests = {};

  // Persistent Voice Room relationships.
  // Live participation and Voice Room belonging are separate concepts.
  final Map<String, Map<String, VoiceRoomMembership>> _memberships = {};

  final StreamController<List<VoiceRoom>> _roomsController =
      StreamController<List<VoiceRoom>>.broadcast();

  final StreamController<String> _changesController =
      StreamController<String>.broadcast();

  bool _started = false;
  bool _disposed = false;
  Future<void>? _disposeFuture;

  StreamSubscription<List<VoiceRoom>>? _liveRoomsSubscription;

  // ==========================================================
  // Phase 5 — Batch 3
  // Disconnect & Reconnection Runtime State
  // ==========================================================

  final Set<String> _disconnectedRooms = <String>{};

  final Map<String, DateTime> _disconnectedAt = <String, DateTime>{};

  // ==========================================================
  // Phase 5 — Batch 4
  // Empty Room Detection & Automatic Cleanup
  // ==========================================================

  static const Duration _emptyRoomGracePeriod = Duration(seconds: 30);

  final Map<String, Timer> _emptyRoomCleanupTimers = <String, Timer>{};

  final Map<String, DateTime> _emptyRoomDetectedAt = <String, DateTime>{};

  final Map<String, StreamSubscription<List<VoiceRoomParticipant>>>
  _participantSubscriptions = {};

  final Map<String, StreamSubscription<List<VoiceRoomChatMessage>>>
  _messageSubscriptions = {};

  final Map<String, StreamSubscription<List<VoiceRoomSpeakRequest>>>
  _requestSubscriptions = {};

  final Map<String, StreamSubscription<List<VoiceRoomMembership>>>
  _membershipSubscriptions = {};

  Stream<List<VoiceRoom>> get roomsStream => _roomsController.stream;

  Stream<String> get changes => _changesController.stream;

  List<VoiceRoom> get liveRooms {
    _ensureStarted();

    final rooms = _rooms
        .where((room) => room.status == VoiceRoomStatus.live)
        .toList();

    rooms.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return List.unmodifiable(rooms);
  }

  Future<void> start() async {
    if (_disposed || _started) {
      return;
    }

    _started = true;

    await _firebase.start();

    // Disposal may have happened while Firebase startup was awaiting.
    if (_disposed) {
      return;
    }

    _liveRoomsSubscription = _firebase.liveRoomsStream().listen(
      _mergeRemoteRooms,
      onError: (_, _) {},
    );
  }

  void _ensureStarted() {
    if (_started || _disposed) {
      return;
    }

    unawaited(start());
  }

  void _mergeRemoteRooms(List<VoiceRoom> remoteRooms) {
    final remoteIds = remoteRooms.map((room) => room.id).toSet();

    _rooms.removeWhere(
      (room) =>
          !remoteIds.contains(room.id) &&
          room.status == VoiceRoomStatus.live &&
          !_pendingRoomCreations.contains(room.id),
    );

    for (final remoteRoom in remoteRooms) {
      final index = _rooms.indexWhere((room) => room.id == remoteRoom.id);

      if (index >= 0) {
        _rooms[index] = remoteRoom;
      } else {
        _rooms.add(remoteRoom);
      }

      VoiceRoomGovernanceService.instance.syncPermanentAuthorities(
        roomId: remoteRoom.id,
        ownerId: remoteRoom.hostId,
        adminIds: remoteRoom.adminIds,
      );

      _listenToRoom(remoteRoom.id);
    }

    _notifyRooms();
  }

  // ==========================================================
  // Phase 5 — Batch 4
  // Empty Room Detection & Automatic Cleanup
  // ==========================================================

  bool _hasActiveParticipants(String roomId) {
    final people = _participants[roomId];

    if (people == null || people.isEmpty) {
      return false;
    }

    return people.isNotEmpty;
  }

  void _cancelEmptyRoomCleanup(String roomId) {
    final timer = _emptyRoomCleanupTimers.remove(roomId);

    if (timer != null) {
      timer.cancel();
    }

    _emptyRoomDetectedAt.remove(roomId);
  }

  void _evaluateEmptyRoomCleanup(String roomId) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      _cancelEmptyRoomCleanup(roomId);
      return;
    }

    // A temporary network disconnect must not be interpreted as
    // an abandoned Voice Room. Batch 3 owns reconnection recovery.
    if (_disconnectedRooms.contains(roomId)) {
      _cancelEmptyRoomCleanup(roomId);
      return;
    }

    if (_hasActiveParticipants(roomId)) {
      _cancelEmptyRoomCleanup(roomId);
      return;
    }

    // Never create duplicate cleanup timers.
    if (_emptyRoomCleanupTimers.containsKey(roomId)) {
      return;
    }

    _emptyRoomDetectedAt[roomId] = DateTime.now();

    _emptyRoomCleanupTimers[roomId] = Timer(_emptyRoomGracePeriod, () {
      _emptyRoomCleanupTimers.remove(roomId);

      final latestRoom = find(roomId);

      if (latestRoom == null || latestRoom.status != VoiceRoomStatus.live) {
        _emptyRoomDetectedAt.remove(roomId);
        return;
      }

      // Someone may have rejoined during the grace period.
      if (_hasActiveParticipants(roomId)) {
        _emptyRoomDetectedAt.remove(roomId);
        return;
      }

      // Reconnection takes priority over automatic cleanup.
      if (_disconnectedRooms.contains(roomId)) {
        _emptyRoomDetectedAt.remove(roomId);
        return;
      }

      _emptyRoomDetectedAt.remove(roomId);

      endRoom(roomId);
    });
  }

  void _listenToRoom(String roomId) {
    if (!_participantSubscriptions.containsKey(roomId)) {
      _participantSubscriptions[roomId] = _firebase
          .participantsStream(roomId)
          .listen((people) {
            _participants[roomId] = people;
            _syncRoomCounts(roomId, pushRemote: false);
            _evaluateEmptyRoomCleanup(roomId);
            _notifyChange(roomId);
          });
    }

    if (!_messageSubscriptions.containsKey(roomId)) {
      _messageSubscriptions[roomId] = _firebase.messagesStream(roomId).listen((
        items,
      ) {
        _messages[roomId] = items;
        _notifyChange(roomId);
      });
    }

    if (!_requestSubscriptions.containsKey(roomId)) {
      _requestSubscriptions[roomId] = _firebase.requestsStream(roomId).listen((
        items,
      ) {
        _requests[roomId] = items;
        _notifyChange(roomId);
      });
    }

    if (!_membershipSubscriptions.containsKey(roomId)) {
      _membershipSubscriptions[roomId] = _firebase
          .membershipsStream(roomId)
          .listen((items) {
            final mapped = <String, VoiceRoomMembership>{};

            for (final item in items) {
              mapped[item.userId] = item;
            }

            _memberships[roomId] = mapped;
            _notifyChange(roomId);
          });
    }
  }

  // ============================================================
  // PULSE EVENT ENGINE — CIRCLES
  // ============================================================

  /// Resolves people who have a meaningful relationship with a Voice Room.
  ///
  /// This intentionally combines:
  /// - persistent Voice Room relationships
  /// - Voice Room Team
  /// - currently active participants
  ///
  /// A Set prevents duplicate recipient delivery.

  /// Resolves everyone meaningfully connected to a Voice Room.
  ///
  /// Includes persistent Voice Room relationships, Voice Room Team members,
  /// and people currently participating in the live conversation.
  /// A Set prevents duplicate Pulse delivery.
  Set<String> _circlePulseRecipients(String roomId) {
    final recipients = <String>{};

    final memberships = _memberships[roomId];
    if (memberships != null) {
      for (final membership in memberships.values) {
        recipients.add(membership.userId);
      }
    }

    final participants = _participants[roomId];
    if (participants != null) {
      for (final participant in participants) {
        recipients.add(participant.userId);
      }
    }

    return recipients;
  }

  void _pulseVoiceRoomCreated(VoiceRoom room) {
    // Personal activity for the host.
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'Your Voice Room is live',
        message: '${room.title} is now open for conversation.',
        actorId: room.hostId,
        actorName: room.hostName,
        roomId: room.id,
        targetId: room.id,
        data: <String, dynamic>{
          'event': 'circle_created',
          'circleTitle': room.title,
        },
        dedupeKey: 'circle-created-${room.id}',
        dedupeDuration: const Duration(days: 1),
      ),
    );

    // Social delivery for people already connected to this Voice Room.
    final recipients = _circlePulseRecipients(room.id);

    if (recipients.isNotEmpty) {
      unawaited(
        PulseService.instance.addForUsers(
          userIds: recipients,
          type: PulseType.circle,
          title: '${room.title} is live',
          message:
              '${room.hostName} opened the Voice Room. Join the conversation when you feel like it.',
          actorId: room.hostId,
          actorName: room.hostName,
          roomId: room.id,
          targetId: room.id,
          data: <String, dynamic>{
            'event': 'circle_live',
            'circleTitle': room.title,
          },
          dedupeKey: 'circle-live-${room.id}',
          dedupeDuration: const Duration(hours: 6),
          excludeActor: true,
        ),
      );
    }
  }

  void _pulseVoiceRoomJoined({
    required VoiceRoom room,
    required String userId,
    required String userName,
  }) {
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'You found a live Voice Room',
        message:
            'You joined ${room.title}. See where the conversation takes you.',
        actorId: userId,
        actorName: userName,
        roomId: room.id,
        targetId: room.id,
        data: <String, dynamic>{
          'event': 'circle_joined',
          'circleTitle': room.title,
        },
        dedupeKey: 'circle-joined-${room.id}-$userId',
        dedupeDuration: const Duration(hours: 12),
      ),
    );
  }

  void _pulseSpeakerMoment({
    required VoiceRoom room,
    required String userId,
    required String userName,
  }) {
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'Your voice joined the Voice Room',
        message: 'You are now part of the conversation in ${room.title}.',
        actorId: userId,
        actorName: userName,
        roomId: room.id,
        targetId: room.id,
        data: <String, dynamic>{
          'event': 'speaker_moment',
          'circleTitle': room.title,
        },
        dedupeKey: 'circle-speaker-${room.id}-$userId',
        dedupeDuration: const Duration(hours: 6),
      ),
    );
  }

  void _pulseConversationMilestone({
    required VoiceRoom room,
    required String userId,
    required String userName,
    required int messagesSent,
  }) {
    if (messagesSent != 5 && messagesSent != 15 && messagesSent != 30) {
      return;
    }

    unawaited(
      PulseService.instance.add(
        type: PulseType.activity,
        title: 'A real conversation is taking shape',
        message: 'You have shared $messagesSent moments in ${room.title}.',
        actorId: userId,
        actorName: userName,
        roomId: room.id,
        targetId: room.id,
        data: <String, dynamic>{
          'event': 'conversation_milestone',
          'messagesSent': messagesSent,
          'circleTitle': room.title,
        },
        dedupeKey: 'circle-conversation-${room.id}-$userId-$messagesSent',
        dedupeDuration: const Duration(days: 30),
      ),
    );
  }

  void _pulseVoiceRoomClosed(VoiceRoom room) {
    // Personal activity for the host.
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'Voice Room ended',
        message: '${room.title} has wrapped up for now.',
        actorId: room.hostId,
        actorName: room.hostName,
        roomId: room.id,
        targetId: room.id,
        data: <String, dynamic>{
          'event': 'circle_closed',
          'circleTitle': room.title,
        },
        dedupeKey: 'circle-closed-${room.id}',
        dedupeDuration: const Duration(days: 1),
      ),
    );

    // Notify people connected to the Voice Room.
    final recipients = _circlePulseRecipients(room.id);

    if (recipients.isNotEmpty) {
      unawaited(
        PulseService.instance.addForUsers(
          userIds: recipients,
          type: PulseType.circle,
          title: '${room.title} wrapped up',
          message:
              'The live conversation has ended. The Voice Room will be here again.',
          actorId: room.hostId,
          actorName: room.hostName,
          roomId: room.id,
          targetId: room.id,
          data: <String, dynamic>{
            'event': 'circle_ended',
            'circleTitle': room.title,
          },
          dedupeKey: 'circle-ended-${room.id}',
          dedupeDuration: const Duration(days: 1),
          excludeActor: true,
        ),
      );
    }
  }

  // ============================================================
  // DUDIVO CIRCLE RELATIONSHIP ENGINE
  // ============================================================
  //
  // 👀 Visitor
  // 🫧 Familiar
  // 🪐 Regular
  // ❤️ Member
  // 🛡️ Voice Room Team
  //
  // This intentionally replaces the traditional "Join Club" model.
  // Relationships evolve naturally through participation, while
  // becoming a Member remains an explicit personal choice.

  /// Persistent Voice Room relationships.
  ///
  /// A user without a stored relationship is considered a Visitor.
  List<VoiceRoomMembership> memberships(String roomId) {
    _ensureStarted();

    final items =
        (_memberships[roomId] ?? const <String, VoiceRoomMembership>{}).values
            .toList();

    items.sort((a, b) => a.connectedAt.compareTo(b.connectedAt));

    return List.unmodifiable(items);
  }

  VoiceRoomMembership? membership(String roomId, String userId) {
    _ensureStarted();
    return _memberships[roomId]?[userId];
  }

  /// Returns the relationship level.
  ///
  /// Users without a persistent relationship are Visitors.
  VoiceRoomMembershipLevel relationshipLevelFor(String roomId, String userId) {
    final room = find(roomId);

    if (room != null) {
      final voiceRole = room.roleFor(userId);

      if (voiceRole == VoiceRoomRole.owner ||
          voiceRole == VoiceRoomRole.admin ||
          voiceRole == VoiceRoomRole.callMod) {
        return VoiceRoomMembershipLevel.circleTeam;
      }
    }

    return membership(roomId, userId)?.level ??
        VoiceRoomMembershipLevel.visitor;
  }

  String relationshipLabelFor(String roomId, String userId) {
    final level = relationshipLevelFor(roomId, userId);

    switch (level) {
      case VoiceRoomMembershipLevel.visitor:
        return '👀 Visitor';
      case VoiceRoomMembershipLevel.familiar:
        return '🫧 Familiar';
      case VoiceRoomMembershipLevel.regular:
        return '🪐 Regular';
      case VoiceRoomMembershipLevel.member:
        return '❤️ Member';
      case VoiceRoomMembershipLevel.circleTeam:
        return '🛡️ Voice Room Team';
    }
  }

  bool isVoiceRoomMember(String roomId, String userId) {
    return membership(roomId, userId)?.isMember ?? false;
  }

  int membershipCount(String roomId) {
    return _memberships[roomId]?.length ?? 0;
  }

  Stream<List<VoiceRoomMembership>> membershipsStream(String roomId) {
    return _firebase.membershipsStream(roomId);
  }

  /// Creates or refreshes a persistent Voice Room relationship.
  ///
  /// The first meaningful interaction moves a person beyond Visitor.
  Future<VoiceRoomMembership> _ensureRelationship({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final now = DateTime.now();

    final roomMemberships = _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    );

    final existing = roomMemberships[userId];

    if (existing != null) {
      final updated = existing.copyWith(userName: userName, lastActiveAt: now);

      roomMemberships[userId] = updated;
      unawaited(_firebase.updateMembership(updated));

      return updated;
    }

    final created = VoiceRoomMembership(
      roomId: roomId,
      userId: userId,
      userName: userName,
      level: VoiceRoomMembershipLevel.familiar,
      connectedAt: now,
      lastActiveAt: now,
    );

    roomMemberships[userId] = created;
    unawaited(_firebase.upsertMembership(created));

    return created;
  }

  /// Records a live Voice Room session.
  Future<void> recordVoiceRoomSession({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final current = await _ensureRelationship(
      roomId: roomId,
      userId: userId,
      userName: userName,
    );

    final updated = _evaluateRelationship(
      current.copyWith(
        lastActiveAt: DateTime.now(),
        sessionsJoined: current.sessionsJoined + 1,
      ),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// Records meaningful Voice Room chat participation.
  Future<void> recordVoiceRoomMessage({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final current = await _ensureRelationship(
      roomId: roomId,
      userId: userId,
      userName: userName,
    );

    final updated = _evaluateRelationship(
      current.copyWith(
        lastActiveAt: DateTime.now(),
        messagesSent: current.messagesSent + 1,
      ),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// Records voice-panel participation.
  Future<void> recordVoiceRoomSpeaking({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final current = await _ensureRelationship(
      roomId: roomId,
      userId: userId,
      userName: userName,
    );

    final updated = _evaluateRelationship(
      current.copyWith(
        lastActiveAt: DateTime.now(),
        speakingSessions: current.speakingSessions + 1,
      ),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// ❤️ Explicit belonging.
  ///
  /// This is intentionally NOT automatic.
  /// Familiar and Regular are earned organically, while Member means:
  /// "I personally choose to belong to this Voice Room."
  Future<bool> chooseVoiceRoomMembership({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final current = await _ensureRelationship(
      roomId: roomId,
      userId: userId,
      userName: userName,
    );

    final updated = current.copyWith(
      level: VoiceRoomMembershipLevel.member,
      lastActiveAt: DateTime.now(),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    )[userId] = updated;

    await _firebase.updateMembership(updated);

    _notifyChange(roomId);
    return true;
  }

  /// Removes only explicit belonging.
  ///
  /// Organic participation history remains, so a user can return to
  /// Familiar/Regular instead of becoming an anonymous stranger again.
  Future<bool> leaveVoiceRoomMembership({
    required String roomId,
    required String userId,
  }) async {
    final current = membership(roomId, userId);

    if (current == null || !current.isMember) {
      return false;
    }

    final updated = _evaluateRelationship(
      current.copyWith(
        level: VoiceRoomMembershipLevel.familiar,
        lastActiveAt: DateTime.now(),
      ),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, VoiceRoomMembership>{},
    )[userId] = updated;

    await _firebase.updateMembership(updated);

    _notifyChange(roomId);
    return true;
  }

  /// Organic progression.
  ///
  /// Familiar:
  ///   First meaningful participation.
  ///
  /// Regular:
  ///   Earned through repeated presence and contribution.
  ///
  /// Member:
  ///   Never automatically assigned.
  VoiceRoomMembership _evaluateRelationship(VoiceRoomMembership membership) {
    if (membership.isMember ||
        membership.level == VoiceRoomMembershipLevel.member) {
      return membership.copyWith(level: VoiceRoomMembershipLevel.member);
    }

    final becomesRegular =
        membership.sessionsJoined >= 5 ||
        membership.messagesSent >= 20 ||
        membership.speakingSessions >= 3;

    if (becomesRegular) {
      return membership.copyWith(level: VoiceRoomMembershipLevel.regular);
    }

    return membership.copyWith(level: VoiceRoomMembershipLevel.familiar);
  }

  VoiceRoom? find(String roomId) {
    _ensureStarted();

    for (final room in _rooms) {
      if (room.id == roomId) {
        return room;
      }
    }

    return null;
  }

  VoiceRoom? room(String roomId) => find(roomId);

  VoiceRoom create({
    required String title,
    required String description,
    required String hostId,
    required String hostName,
    String? topic,
    bool isPrivate = false,
  }) {
    _ensureStarted();

    final now = DateTime.now();

    final roomId = 'circle-${now.microsecondsSinceEpoch}-$hostId';

    final room = VoiceRoom(
      id: roomId,
      title: title.trim(),
      description: description.trim(),
      hostId: hostId,
      hostName: hostName.trim(),
      topic: topic,
      isPrivate: isPrivate,
      slowChatEnabled: false,
      createdAt: now,
      speakerIds: const [],
      listenerIds: const [],
      coHostIds: const [],
      coOwnerIds: const [],
      callModIds: const [],
    );

    _rooms.add(room);
    _pendingRoomCreations.add(roomId);

    final owner = VoiceRoomParticipant(
      userId: hostId,
      name: hostName,
      role: VoiceRoomRole.owner,
      muted: false,
      joinedAt: now,
    );

    _participants[roomId] = [owner];
    _messages[roomId] = [];
    _requests[roomId] = [];

    _listenToRoom(roomId);

    _syncRoomCounts(roomId, pushRemote: false);

    unawaited(_persistCreatedRoom(roomId, owner));

    _notifyRooms();
    _notifyChange(roomId);

    return find(roomId)!;
  }

  bool joinAsListener({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    _ensureStarted();

    final currentRoom = find(roomId);

    if (currentRoom == null || currentRoom.status != VoiceRoomStatus.live) {
      return false;
    }

    if (!VoiceRoomSafetyRuntime.instance.canJoin(
      roomId: roomId,
      userId: userId,
    )) {
      return false;
    }

    final list = _participants.putIfAbsent(
      roomId,
      () => <VoiceRoomParticipant>[],
    );

    final existingIndex = list.indexWhere((person) => person.userId == userId);

    if (existingIndex >= 0) {
      return true;
    }

    final participant = VoiceRoomParticipant(
      userId: userId,
      name: userName,
      role: VoiceRoomRole.listener,
      muted: true,
      joinedAt: DateTime.now(),
    );

    list.add(participant);

    _recordVoiceRoomVisit(roomId: roomId, userId: userId, userName: userName);

    final joinedRoom = find(roomId);
    if (joinedRoom != null) {
      _pulseVoiceRoomJoined(
        room: joinedRoom,
        userId: userId,
        userName: userName,
      );
    }

    _cancelEmptyRoomCleanup(roomId);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.upsertParticipant(roomId, participant));

    _notifyChange(roomId);

    return true;
  }

  /// Moves a participant back to the audience/listener area.
  ///
  /// This is session-level speaker moderation and does not affect
  /// Voice Room membership or permanent identity.
  bool canModerateParticipant({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    return VoiceRoomGovernanceService.instance.canModerateUser(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    );
  }

  bool canApproveParticipant({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (actorId == targetUserId) {
      return false;
    }

    final governance = VoiceRoomGovernanceService.instance;

    if (!governance.canSessionModerate(roomId: roomId, userId: actorId)) {
      return false;
    }

    final targetParticipant = participant(roomId, targetUserId);

    if (targetParticipant == null ||
        targetParticipant.role != VoiceRoomRole.listener) {
      return false;
    }

    final targetAuthority = governance.authority(
      roomId: roomId,
      userId: targetUserId,
    );

    if (targetAuthority == VoiceRoomAuthority.normal) {
      return true;
    }

    return governance.canManageSessionRole(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    );
  }

  bool moveToListener({required String roomId, required String userId}) {
    final room = find(roomId);

    if (room == null) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final existing = list[index];

    if (existing.role == VoiceRoomRole.owner) {
      return false;
    }

    list[index] = existing.copyWith(
      role: VoiceRoomRole.listener,
      muted: true,
      handRaised: false,
    );

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: userId,
        role: VoiceRoomRole.listener,
        muted: true,
        handRaised: false,
      ),
    );
    _syncRoomCounts(roomId, pushRemote: true);
    _notifyChange(roomId);

    return true;
  }

  bool leave({required String roomId, required String userId}) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final existing = participant(roomId, userId);

    if (existing != null) {
      _rejectPendingSpeakRequestsForUser(roomId: roomId, userId: userId);
    }

    list.removeWhere((person) => person.userId == userId);

    if (userId == currentRoom.hostId) {
      return endRoom(roomId);
    }

    // A deliberate leave is not a temporary disconnect.
    _clearRoomRuntimeState(roomId);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _evaluateEmptyRoomCleanup(roomId);

    if (existing != null) {
      _notifyChange(roomId);
      return true;
    }

    return false;
  }

  bool endRoom(String roomId) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return false;
    }

    _cancelEmptyRoomCleanup(roomId);

    // A closed room must not retain pending speak requests.
    _rejectAllPendingSpeakRequests(roomId);

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index >= 0) {
      _rooms[index] = currentRoom.copyWith(status: VoiceRoomStatus.ended);
    }

    final closingRoom = find(roomId);
    if (closingRoom != null) {
      _pulseVoiceRoomClosed(closingRoom);
    }

    unawaited(_firebase.endRoom(roomId));

    // Batch 3: clear disconnect/reconnection runtime state.
    _clearRoomRuntimeState(roomId);

    // Session-only Call Mod permissions end with the live room.
    VoiceRoomGovernanceService.instance.clearSessionRoles(roomId);

    // Batch 6: live safety restrictions are session-scoped.
    VoiceRoomSafetyRuntime.instance.endSession(roomId: roomId);

    // Room listeners are no longer needed after permanent closure.
    unawaited(_disposeRoomSubscriptions(roomId));

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  bool closeVoiceRoom({required String roomId, required String userId}) {
    final currentRoom = find(roomId);

    if (currentRoom == null || !currentRoom.canEndVoiceRoom(userId)) {
      return false;
    }

    return endRoom(roomId);
  }

  List<VoiceRoomParticipant> participants(String roomId) {
    return List.unmodifiable(
      _participants[roomId] ?? const <VoiceRoomParticipant>[],
    );
  }

  VoiceRoomParticipant? participant(String roomId, String userId) {
    final people = _participants[roomId];

    if (people == null) {
      return null;
    }

    for (final person in people) {
      if (person.userId == userId) {
        return person;
      }
    }

    return null;
  }

  bool setParticipantMuted({
    required String roomId,
    required String actorId,
    required String targetUserId,
    required bool muted,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    final people = _participants[roomId];

    if (people == null) {
      return false;
    }

    final index = people.indexWhere((person) => person.userId == targetUserId);

    if (index < 0) {
      return false;
    }

    final person = people[index];

    if (person.role == VoiceRoomRole.listener) {
      return false;
    }

    final updated = person.copyWith(muted: muted);

    people[index] = updated;

    unawaited(
      _firebase.setMuted(roomId: roomId, userId: targetUserId, muted: muted),
    );

    _notifyChange(roomId);

    return true;
  }

  bool moderateMoveToListener({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    return moveToListener(roomId: roomId, userId: targetUserId);
  }

  bool moderateRemoveParticipant({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    return removeParticipant(roomId: roomId, userId: targetUserId);
  }

  bool toggleMute({required String roomId, required String userId}) {
    final people = _participants[roomId];

    if (people == null) {
      return false;
    }

    final index = people.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final person = people[index];

    if (person.role == VoiceRoomRole.listener) {
      return false;
    }

    final updated = person.copyWith(muted: !person.muted);

    people[index] = updated;

    unawaited(
      _firebase.setMuted(roomId: roomId, userId: userId, muted: updated.muted),
    );

    _notifyChange(roomId);

    return true;
  }

  void _rejectAllPendingSpeakRequests(String roomId) {
    final requests = _requests[roomId];
    if (requests == null) return;

    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];
      if (request.status != VoiceRoomSpeakRequestStatus.pending) {
        continue;
      }

      final rejected = VoiceRoomSpeakRequest(
        id: request.id,
        roomId: request.roomId,
        userId: request.userId,
        userName: request.userName,
        createdAt: request.createdAt,
        status: VoiceRoomSpeakRequestStatus.rejected,
      );

      requests[i] = rejected;
      unawaited(_firebase.updateSpeakRequest(rejected));
    }
  }

  void _rejectPendingSpeakRequestsForUser({
    required String roomId,
    required String userId,
  }) {
    final requests = _requests[roomId];

    if (requests == null) {
      return;
    }

    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];

      if (request.userId != userId ||
          request.status != VoiceRoomSpeakRequestStatus.pending) {
        continue;
      }

      final rejected = VoiceRoomSpeakRequest(
        id: request.id,
        roomId: request.roomId,
        userId: request.userId,
        userName: request.userName,
        createdAt: request.createdAt,
        status: VoiceRoomSpeakRequestStatus.rejected,
      );

      requests[i] = rejected;
      unawaited(_firebase.updateSpeakRequest(rejected));
    }
  }

  bool requestToSpeak({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final currentRoom = find(roomId);

    if (currentRoom == null || currentRoom.status != VoiceRoomStatus.live) {
      return false;
    }

    final person = participant(roomId, userId);

    if (person == null || person.role != VoiceRoomRole.listener) {
      return false;
    }

    if (!VoiceRoomSafetyRuntime.instance.canSpeak(
      roomId: roomId,
      userId: userId,
    )) {
      return false;
    }

    final people = _participants[roomId];

    if (people == null) {
      return false;
    }

    final index = people.indexWhere((item) => item.userId == userId);

    if (index < 0) {
      return false;
    }

    final requests = _requests.putIfAbsent(
      roomId,
      () => <VoiceRoomSpeakRequest>[],
    );

    final existing = requests.any(
      (request) =>
          request.userId == userId &&
          request.status == VoiceRoomSpeakRequestStatus.pending,
    );

    if (existing) {
      return false;
    }

    final request = VoiceRoomSpeakRequest(
      id: 'request-${DateTime.now().microsecondsSinceEpoch}-$userId',
      roomId: roomId,
      userId: userId,
      userName: userName,
      createdAt: DateTime.now(),
    );

    final updatedParticipant = people[index].copyWith(handRaised: true);
    requests.add(request);

    people[index] = updatedParticipant;

    unawaited(_firebase.createSpeakRequest(request));

    unawaited(
      _firebase.setHandRaised(roomId: roomId, userId: userId, handRaised: true),
    );

    _notifyChange(roomId);

    return true;
  }

  List<VoiceRoomSpeakRequest> pendingSpeakRequests(String roomId) {
    return List.unmodifiable(
      (_requests[roomId] ?? const <VoiceRoomSpeakRequest>[])
          .where(
            (request) => request.status == VoiceRoomSpeakRequestStatus.pending,
          )
          .toList(),
    );
  }

  bool approveSpeaker({
    required String roomId,
    required String actorId,
    required String userId,
  }) {
    if (!canApproveParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: userId,
    )) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role != VoiceRoomRole.listener) {
      return false;
    }

    final safetyRuntime = VoiceRoomSafetyRuntime.instance;

    if (!safetyRuntime.canRequestPanel(roomId: roomId, userId: userId) ||
        !safetyRuntime.canSpeak(roomId: roomId, userId: userId)) {
      return false;
    }

    final updated = person.copyWith(
      role: VoiceRoomRole.speaker,
      muted: true,
      handRaised: false,
    );

    _recordVoiceRoomSpeaking(roomId: roomId, userId: userId);

    final speakingRoom = find(roomId);
    final speakingParticipant = participant(roomId, userId);

    if (speakingRoom != null && speakingParticipant != null) {
      _pulseSpeakerMoment(
        room: speakingRoom,
        userId: userId,
        userName: speakingParticipant.name,
      );
    }

    list[index] = updated;

    final requests = _requests[roomId];

    if (requests != null) {
      for (var i = 0; i < requests.length; i++) {
        final request = requests[i];

        if (request.userId == userId &&
            request.status == VoiceRoomSpeakRequestStatus.pending) {
          final updatedRequest = VoiceRoomSpeakRequest(
            id: request.id,
            roomId: request.roomId,
            userId: request.userId,
            userName: request.userName,
            createdAt: request.createdAt,
            status: VoiceRoomSpeakRequestStatus.approved,
          );

          requests[i] = updatedRequest;

          unawaited(_firebase.updateSpeakRequest(updatedRequest));
        }
      }
    }

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: userId,
        role: VoiceRoomRole.speaker,
        muted: true,
        handRaised: false,
      ),
    );

    _notifyChange(roomId);

    return true;
  }

  bool rejectSpeakerRequest({required String roomId, required String userId}) {
    final requests = _requests[roomId];

    if (requests == null) {
      return false;
    }

    var changed = false;

    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];

      if (request.userId == userId &&
          request.status == VoiceRoomSpeakRequestStatus.pending) {
        final rejected = VoiceRoomSpeakRequest(
          id: request.id,
          roomId: request.roomId,
          userId: request.userId,
          userName: request.userName,
          createdAt: request.createdAt,
          status: VoiceRoomSpeakRequestStatus.rejected,
        );

        requests[i] = rejected;

        unawaited(_firebase.updateSpeakRequest(rejected));

        changed = true;
      }
    }

    final people = _participants[roomId];

    if (people != null) {
      final index = people.indexWhere((person) => person.userId == userId);

      if (index >= 0) {
        final updated = people[index].copyWith(handRaised: false);

        people[index] = updated;

        unawaited(
          _firebase.updateParticipant(roomId: roomId, participant: updated),
        );
      }
    }

    if (changed) {
      _notifyChange(roomId);
    }

    return changed;
  }

  bool removeParticipant({required String roomId, required String userId}) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role == VoiceRoomRole.owner) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.removeFromSession(
      roomId: roomId,
      userId: userId,
      reason: 'Removed from the live Voice Room session',
    );

    list.removeAt(index);

    _rejectPendingSpeakRequestsForUser(roomId: roomId, userId: userId);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _notifyChange(roomId);

    return true;
  }

  /// Removes a participant completely from the current Voice Room session.
  ///
  /// Unlike [removeSpeaker], this removes the participant from the live room
  /// rather than only moving them back into the listener area.

  bool removeSpeaker({required String roomId, required String userId}) {
    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role == VoiceRoomRole.owner ||
        person.role == VoiceRoomRole.listener) {
      return false;
    }

    final updated = person.copyWith(
      role: VoiceRoomRole.listener,
      muted: true,
      handRaised: false,
    );

    list[index] = updated;

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: userId,
        role: VoiceRoomRole.listener,
        muted: true,
        handRaised: false,
      ),
    );

    _notifyChange(roomId);

    return true;
  }

  bool toggleHand({required String roomId, required String userId}) {
    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    final person = list[index];

    if (person.role != VoiceRoomRole.listener) {
      return false;
    }

    final updated = person.copyWith(handRaised: !person.handRaised);

    list[index] = updated;

    unawaited(
      _firebase.setHandRaised(
        roomId: roomId,
        userId: userId,
        handRaised: updated.handRaised,
      ),
    );

    _notifyChange(roomId);

    return true;
  }

  List<VoiceRoomChatMessage> messages(String roomId) {
    return List.unmodifiable(
      _messages[roomId] ?? const <VoiceRoomChatMessage>[],
    );
  }

  VoiceRoomChatMessage? addMessage({
    required String roomId,
    required String userId,
    required String userName,
    required String text,
  }) {
    if (find(roomId) == null) {
      return null;
    }

    final clean = text.trim();

    if (clean.isEmpty) {
      return null;
    }

    final message = VoiceRoomChatMessage(
      id: 'message-${DateTime.now().microsecondsSinceEpoch}-$userId',
      roomId: roomId,
      userId: userId,
      userName: userName,
      text: clean,
      createdAt: DateTime.now(),
    );

    _messages.putIfAbsent(roomId, () => <VoiceRoomChatMessage>[]).add(message);

    _recordVoiceRoomMessage(roomId: roomId, userId: userId, userName: userName);

    final updatedMembership = membership(roomId, userId);
    final messageRoom = find(roomId);

    if (updatedMembership != null && messageRoom != null) {
      _pulseConversationMilestone(
        room: messageRoom,
        userId: userId,
        userName: userName,
        messagesSent: updatedMembership.messagesSent,
      );
    }

    unawaited(_firebase.addMessage(message));

    _notifyChange(roomId);

    return message;
  }

  bool addReaction({
    required String roomId,
    required String messageId,
    required String userId,
    required String emoji,
  }) {
    final list = _messages[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((message) => message.id == messageId);

    if (index < 0) {
      return false;
    }

    final message = list[index];

    final reactions = Map<String, List<String>>.from(message.reactions);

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

    final updated = message.copyWith(reactions: reactions);

    list[index] = updated;

    unawaited(
      _firebase.toggleReaction(
        roomId: roomId,
        messageId: messageId,
        userId: userId,
        emoji: emoji,
      ),
    );

    _notifyChange(roomId);

    return true;
  }

  bool updateSlowChat({required String roomId, required bool enabled}) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return false;
    }

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index < 0) {
      return false;
    }

    final updated = currentRoom.copyWith(slowChatEnabled: enabled);

    _rooms[index] = updated;

    unawaited(_firebase.updateRoomSlowChat(roomId: roomId, enabled: enabled));

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  bool updateVoiceRoom({
    required String roomId,
    String? title,
    String? description,
    bool? isPrivate,
  }) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return false;
    }

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index < 0) {
      return false;
    }

    final updated = currentRoom.copyWith(
      title: title,
      description: description,
      isPrivate: isPrivate,
    );

    _rooms[index] = updated;

    unawaited(
      _firebase.updateRoomDetails(
        roomId: roomId,
        title: title,
        description: description,
        isPrivate: isPrivate,
      ),
    );

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  // ================================================================
  // CIRCLE GRAVITY + CLAIM YOUR PLACE
  // ================================================================

  /// Returns the user's remembered relationship with a Voice Room.
  ///
  /// If no relationship exists yet, the user is simply a Visitor.
  VoiceRoomMembership? voiceRoomConnection({
    required String roomId,
    required String userId,
  }) {
    return _memberships[roomId]?[userId];
  }

  /// Determines whether the user has naturally developed enough
  /// connection for DUDIVO to offer the "Claim Your Place" moment.
  ///
  /// This NEVER grants membership automatically.
  bool shouldOfferClaimYourPlace({
    required String roomId,
    required String userId,
  }) {
    final membership = voiceRoomConnection(roomId: roomId, userId: userId);

    if (membership == null ||
        membership.isMember ||
        membership.isVoiceRoomTeam ||
        membership.hasClaimedPlace) {
      return false;
    }

    // Meaningful connection threshold.
    return membership.level == VoiceRoomMembershipLevel.regular ||
        membership.visits >= 5 ||
        membership.sessionsJoined >= 5 ||
        membership.messagesSent >= 8 ||
        membership.speakingSessions >= 2;
  }

  /// Contextual emotional presentation for the UI.
  ///
  /// The UI should show this naturally, not as a permanent generic
  /// membership button.
  VoiceRoomGravityPrompt voiceRoomGravityPrompt({
    required String roomId,
    required String userId,
    required String voiceRoomName,
  }) {
    final membership = voiceRoomConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return const VoiceRoomGravityPrompt(
        title: '',
        message: '',
        eligible: false,
      );
    }

    if (membership.isMember) {
      return VoiceRoomGravityPrompt(
        title: 'This Voice Room is with you.',
        message: "You have a place in $voiceRoomName's Voice Room.",
        actionLabel: 'YOUR PLACE',
        eligible: false,
      );
    }

    if (!shouldOfferClaimYourPlace(roomId: roomId, userId: userId)) {
      return const VoiceRoomGravityPrompt(
        title: '',
        message: '',
        eligible: false,
      );
    }

    if (membership.visits >= 5) {
      return VoiceRoomGravityPrompt(
        title: "You've found your way back here.",
        message:
            '$voiceRoomName has noticed you returning. '
            'This Voice Room feels familiar.',
        eligible: true,
      );
    }

    if (membership.speakingSessions >= 2) {
      return VoiceRoomGravityPrompt(
        title: 'Your voice belongs in this space.',
        message:
            "You've already shared moments with $voiceRoomName. "
            'Keep this Voice Room close.',
        eligible: true,
      );
    }

    return VoiceRoomGravityPrompt(
      title: 'You seem to like it here.',
      message:
          '$voiceRoomName has become part of your journey. '
          'Keep this Voice Room with you?',
      eligible: true,
    );
  }

  /// Explicit consent action.
  ///
  /// This is the ONLY path that converts a relationship into permanent
  /// Voice Room membership. Familiarity alone never does this.
  bool claimYourPlace({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();

    final existing = voiceRoomConnection(roomId: roomId, userId: userId);

    final membership =
        existing ??
        VoiceRoomMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          connectedAt: now,
          lastActiveAt: now,
          visits: 1,
          sessionsJoined: 1,
        );

    if (membership.isVoiceRoomTeam) {
      return false;
    }

    final story = [...membership.story];

    if (!membership.hasMilestone(
      VoiceRoomMembershipMilestoneType.placeClaimed,
    )) {
      story.add(
        VoiceRoomMembershipMilestone(
          type: VoiceRoomMembershipMilestoneType.placeClaimed,
          happenedAt: now,
        ),
      );
    }

    final claimed = membership.copyWith(
      userName: userName,
      level: VoiceRoomMembershipLevel.member,
      claimedAt: now,
      lastActiveAt: now,
      story: story,
    );

    _storeMembership(claimed);
    _notifyChange(roomId);

    return true;
  }

  /// Presentation data for the user's conceptual personal place.
  ///
  /// A Place is identity/history, never a limited physical capacity.
  VoiceRoomPersonalPlace? personalVoiceRoomPlace({
    required String roomId,
    required String userId,
  }) {
    final membership = voiceRoomConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return null;
    }

    String title;
    String subtitle;

    if (membership.isVoiceRoomTeam) {
      title = 'Voice Room Team';
      subtitle = 'Helping shape this Voice Room';
    } else if (membership.isMember) {
      title = membership.visits <= 5
          ? 'Early Explorer'
          : membership.visits >= 25
          ? 'Voice Room Keeper'
          : 'Claimed Place';
      subtitle = 'A remembered part of this Voice Room';
    } else if (membership.isRegular) {
      title = 'Orbiting';
      subtitle = 'This Voice Room has become familiar';
    } else if (membership.isFamiliar) {
      title = 'Finding Your Way';
      subtitle = 'You have returned here before';
    } else {
      title = 'Exploring';
      subtitle = 'Every Voice Room begins with a visit';
    }

    return VoiceRoomPersonalPlace(
      title: title,
      subtitle: subtitle,
      connectionLabel: '${membership.levelEmoji} ${membership.levelLabel}',
      connectedAt: membership.connectedAt,
      claimedAt: membership.claimedAt,
      showClaimedDate: membership.showClaimedDate,
    );
  }

  /// Records a natural return to the Voice Room.
  void _recordVoiceRoomVisit({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    if (existing == null) {
      _storeMembership(
        VoiceRoomMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          level: VoiceRoomMembershipLevel.visitor,
          connectedAt: now,
          lastActiveAt: now,
          visits: 1,
          sessionsJoined: 1,
          story: [
            VoiceRoomMembershipMilestone(
              type: VoiceRoomMembershipMilestoneType.firstDiscovered,
              happenedAt: now,
            ),
          ],
        ),
      );
      return;
    }

    final visits = existing.visits + 1;
    final sessions = existing.sessionsJoined + 1;

    final updated = existing.copyWith(
      userName: userName,
      lastActiveAt: now,
      visits: visits,
      sessionsJoined: sessions,
      level: _automaticRelationshipLevel(
        existing: existing,
        visits: visits,
        sessionsJoined: sessions,
        messagesSent: existing.messagesSent,
        speakingSessions: existing.speakingSessions,
      ),
    );

    _storeMembership(updated);
  }

  /// Records meaningful public Voice Room conversation.
  void _recordVoiceRoomMessage({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    final base =
        existing ??
        VoiceRoomMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          connectedAt: now,
          lastActiveAt: now,
          visits: 1,
          sessionsJoined: 1,
        );

    final messages = base.messagesSent + 1;

    _storeMembership(
      base.copyWith(
        userName: userName,
        lastActiveAt: now,
        messagesSent: messages,
        level: _automaticRelationshipLevel(
          existing: base,
          visits: base.visits,
          sessionsJoined: base.sessionsJoined,
          messagesSent: messages,
          speakingSessions: base.speakingSessions,
        ),
      ),
    );
  }

  /// Records participation as a speaker.
  void _recordVoiceRoomSpeaking({
    required String roomId,
    required String userId,
  }) {
    final existing = _memberships[roomId]?[userId];

    if (existing == null) {
      return;
    }

    final speaking = existing.speakingSessions + 1;

    _storeMembership(
      existing.copyWith(
        lastActiveAt: DateTime.now(),
        speakingSessions: speaking,
        level: _automaticRelationshipLevel(
          existing: existing,
          visits: existing.visits,
          sessionsJoined: existing.sessionsJoined,
          messagesSent: existing.messagesSent,
          speakingSessions: speaking,
        ),
      ),
    );
  }

  /// Automatic relationship recognition.
  ///
  /// Crucially, this method NEVER returns Member.
  /// Member requires explicit Claim Your Place consent.
  VoiceRoomMembershipLevel _automaticRelationshipLevel({
    required VoiceRoomMembership existing,
    required int visits,
    required int sessionsJoined,
    required int messagesSent,
    required int speakingSessions,
  }) {
    if (existing.isVoiceRoomTeam) {
      return VoiceRoomMembershipLevel.circleTeam;
    }

    if (existing.isMember) {
      return VoiceRoomMembershipLevel.member;
    }

    final meaningfulConnection =
        visits >= 5 ||
        sessionsJoined >= 5 ||
        messagesSent >= 8 ||
        speakingSessions >= 2;

    if (meaningfulConnection) {
      return VoiceRoomMembershipLevel.regular;
    }

    final familiar =
        visits >= 2 ||
        sessionsJoined >= 2 ||
        messagesSent >= 2 ||
        speakingSessions >= 1;

    if (familiar) {
      return VoiceRoomMembershipLevel.familiar;
    }

    return VoiceRoomMembershipLevel.visitor;
  }

  /// Voice Room management roles automatically appear as Voice Room Team.
  void _markVoiceRoomTeam({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    final base =
        existing ??
        VoiceRoomMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          connectedAt: now,
          lastActiveAt: now,
          story: [
            VoiceRoomMembershipMilestone(
              type: VoiceRoomMembershipMilestoneType.firstDiscovered,
              happenedAt: now,
            ),
          ],
        );

    final story = [...base.story];

    if (!base.hasMilestone(VoiceRoomMembershipMilestoneType.becameCircleTeam)) {
      story.add(
        VoiceRoomMembershipMilestone(
          type: VoiceRoomMembershipMilestoneType.becameCircleTeam,
          happenedAt: now,
        ),
      );
    }

    _storeMembership(
      base.copyWith(
        userName: userName,
        level: VoiceRoomMembershipLevel.circleTeam,
        lastActiveAt: now,
        story: story,
      ),
    );
  }

  // ================================================================
  // CIRCLE STORY + IDENTITY PRIVACY
  // ================================================================

  /// Returns Voice Room Story milestones.
  ///
  /// Owner visibility rules are handled by the UI/viewer context.
  List<VoiceRoomMembershipMilestone> voiceRoomStory({
    required String roomId,
    required String userId,
    bool includeHidden = false,
  }) {
    final membership = voiceRoomConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return const <VoiceRoomMembershipMilestone>[];
    }

    final items = includeHidden
        ? membership.story.toList()
        : membership.story.where((item) => item.visible).toList();

    items.sort((a, b) => a.happenedAt.compareTo(b.happenedAt));

    return List.unmodifiable(items);
  }

  /// Controls whether the user's claimed date is visible to ordinary viewers.
  ///
  /// The user always retains access to their own date.
  /// Voice Room Owner override is applied by the viewer UI.
  bool setClaimedDateVisibility({
    required String roomId,
    required String userId,
    required bool visible,
  }) {
    final existing = voiceRoomConnection(roomId: roomId, userId: userId);

    if (existing == null || !existing.hasClaimedPlace) {
      return false;
    }

    _storeMembership(
      existing.copyWith(showClaimedDate: visible, lastActiveAt: DateTime.now()),
    );

    _notifyChange(roomId);
    return true;
  }

  /// Updates Voice Room Story visibility without deleting the milestone.
  bool setVoiceRoomStoryMilestoneVisibility({
    required String roomId,
    required String userId,
    required VoiceRoomMembershipMilestoneType type,
    required bool visible,
  }) {
    final existing = voiceRoomConnection(roomId: roomId, userId: userId);

    if (existing == null) {
      return false;
    }

    var found = false;

    final story = existing.story.map((item) {
      if (item.type == type) {
        found = true;
        return item.copyWith(visible: visible);
      }
      return item;
    }).toList();

    if (!found) {
      return false;
    }

    _storeMembership(
      existing.copyWith(story: story, lastActiveAt: DateTime.now()),
    );

    _notifyChange(roomId);
    return true;
  }

  /// Adds a milestone once.
  // ignore: unused_element
  void _recordVoiceRoomStoryMilestone({
    required VoiceRoomMembership membership,
    required VoiceRoomMembershipMilestoneType type,
    DateTime? happenedAt,
    bool visible = true,
  }) {
    if (membership.hasMilestone(type)) {
      return;
    }

    final story = [
      ...membership.story,
      VoiceRoomMembershipMilestone(
        type: type,
        happenedAt: happenedAt ?? DateTime.now(),
        visible: visible,
      ),
    ];

    _storeMembership(
      membership.copyWith(
        story: story,
        lastActiveAt: happenedAt ?? DateTime.now(),
      ),
    );
  }

  void _storeMembership(VoiceRoomMembership membership) {
    _memberships.putIfAbsent(
      membership.roomId,
      () => <String, VoiceRoomMembership>{},
    )[membership.userId] = membership;

    unawaited(_firebase.upsertMembership(membership));
  }

  void _syncRoomCounts(String roomId, {bool pushRemote = false}) {
    final currentRoom = find(roomId);

    if (currentRoom == null) {
      return;
    }

    final people = _participants[roomId] ?? const <VoiceRoomParticipant>[];

    final speakerIds = <String>[];
    final listenerIds = <String>[];
    final coHostIds = <String>[];
    final coOwnerIds = <String>[];

    for (final person in people) {
      // Owner and Admin are persistent Voice Room Team identities.
      //
      // Call Mod is intentionally NOT included here:
      // it is a temporary permission for the current live session only.
      if (person.role == VoiceRoomRole.owner ||
          person.role == VoiceRoomRole.admin) {
        _markVoiceRoomTeam(
          roomId: roomId,
          userId: person.userId,
          userName: person.name,
        );
      }

      switch (person.role) {
        case VoiceRoomRole.owner:
          break;

        case VoiceRoomRole.admin:
          coHostIds.add(person.userId);
          break;

        case VoiceRoomRole.callMod:
          break;

        case VoiceRoomRole.speaker:
          speakerIds.add(person.userId);
          break;

        case VoiceRoomRole.listener:
          listenerIds.add(person.userId);
          break;
      }
    }

    final updated = currentRoom.copyWith(
      speakerIds: speakerIds,
      listenerIds: listenerIds,
      coHostIds: coHostIds,
      coOwnerIds: coOwnerIds,
      callModIds: const [],
    );

    VoiceRoomGovernanceService.instance.syncPermanentAuthorities(
      roomId: roomId,
      ownerId: updated.hostId,
      adminIds: updated.adminIds,
    );

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index >= 0) {
      _rooms[index] = updated;
    }

    if (pushRemote) {
      unawaited(
        _firebase.updateRoomCounts(
          roomId: roomId,
          speakerIds: speakerIds,
          listenerIds: listenerIds,
          coHostIds: coHostIds,
          coOwnerIds: coOwnerIds,
          callModIds: const [],
        ),
      );
    }

    _notifyRooms();
  }

  void _notifyRooms() {
    if (!_roomsController.isClosed) {
      _roomsController.add(liveRooms);
    }
  }

  void _notifyChange(String roomId) {
    if (!_changesController.isClosed) {
      _changesController.add(roomId);
    }
  }

  // ==========================================================
  // Phase 5 — Batch 3
  // Disconnect & Reconnection Runtime Reliability
  // ==========================================================

  bool isRoomDisconnected(String roomId) {
    return _disconnectedRooms.contains(roomId);
  }

  DateTime? disconnectedAt(String roomId) {
    return _disconnectedAt[roomId];
  }

  /// Marks a Voice Room runtime as temporarily disconnected.
  ///
  /// This does not remove participants or end the Voice Room. It preserves
  /// local room state so the runtime can reconnect safely.
  bool markDisconnected(String roomId) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    _disconnectedRooms.add(roomId);
    _disconnectedAt[roomId] = DateTime.now();

    _notifyChange(roomId);

    return true;
  }

  /// Restores active runtime state after connectivity returns.
  ///
  /// Existing Firebase subscriptions remain the source of truth. Calling
  /// _listenToRoom is safe because duplicate subscriptions are prevented.
  bool markReconnected(String roomId) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    _disconnectedRooms.remove(roomId);
    _disconnectedAt.remove(roomId);

    _listenToRoom(roomId);
    _notifyChange(roomId);

    return true;
  }

  void _clearRoomRuntimeState(String roomId) {
    _disconnectedRooms.remove(roomId);
    _disconnectedAt.remove(roomId);
  }

  Future<void> _persistCreatedRoom(
    String roomId,
    VoiceRoomParticipant owner,
  ) async {
    try {
      final room = find(roomId);
      if (room == null) {
        _pendingRoomCreations.remove(roomId);
        return;
      }

      await _firebase.createRoom(room, <VoiceRoomParticipant>[owner]);

      _pendingRoomCreations.remove(roomId);

      // Service disposal takes precedence over post-creation notifications.
      if (_disposed) {
        return;
      }

      // Only announce a room that still exists locally and whose
      // initial Firebase transaction completed successfully.
      final persistedRoom = find(roomId);
      if (persistedRoom != null) {
        _pulseVoiceRoomCreated(persistedRoom);
      }
    } catch (error, stackTrace) {
      _pendingRoomCreations.remove(roomId);

      if (!_disposed) {
        await _rollbackFailedRoomCreation(roomId);
      }

      developer.log(
        'Voice Room creation failed: $roomId',
        name: 'DUDIVO.VoiceRoomService',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _rollbackFailedRoomCreation(String roomId) async {
    _cancelEmptyRoomCleanup(roomId);
    _clearRoomRuntimeState(roomId);

    _rooms.removeWhere((room) => room.id == roomId);

    _participants.remove(roomId);
    _messages.remove(roomId);
    _requests.remove(roomId);
    _memberships.remove(roomId);

    await _disposeRoomSubscriptions(roomId);

    VoiceRoomSafetyRuntime.instance.endSession(roomId: roomId);

    _notifyRooms();
    _notifyChange(roomId);
  }

  Future<void> _disposeRoomSubscriptions(String roomId) async {
    final participantSubscription = _participantSubscriptions.remove(roomId);
    if (participantSubscription != null) {
      await participantSubscription.cancel();
    }

    final messageSubscription = _messageSubscriptions.remove(roomId);
    if (messageSubscription != null) {
      await messageSubscription.cancel();
    }

    final requestSubscription = _requestSubscriptions.remove(roomId);
    if (requestSubscription != null) {
      await requestSubscription.cancel();
    }

    final membershipSubscription = _membershipSubscriptions.remove(roomId);
    if (membershipSubscription != null) {
      await membershipSubscription.cancel();
    }
  }

  // ==========================================================
  // Phase 5 — Batch 2
  // Voice Room Lifecycle Reliability
  // ==========================================================

  /// Transfers Voice Room ownership to an existing participant.
  ///
  /// The current host must explicitly initiate this operation.
  /// The new host cannot be a listener-only placeholder outside
  /// the active participant list.
  bool transferHost({
    required String roomId,
    required String currentHostId,
    required String newHostId,
  }) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    if (room.hostId != currentHostId || currentHostId == newHostId) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null || list.isEmpty) {
      return false;
    }

    final currentHostIndex = list.indexWhere(
      (person) => person.userId == currentHostId,
    );

    final newHostIndex = list.indexWhere(
      (person) => person.userId == newHostId,
    );

    if (currentHostIndex < 0 || newHostIndex < 0) {
      return false;
    }

    final previousHost = list[currentHostIndex];
    final incomingHost = list[newHostIndex];

    // Preserve the previous host in the room as an admin-level
    // participant rather than disconnecting them.
    list[currentHostIndex] = previousHost.copyWith(
      role: VoiceRoomRole.admin,
      muted: false,
      handRaised: false,
    );

    list[newHostIndex] = incomingHost.copyWith(
      role: VoiceRoomRole.owner,
      muted: false,
      handRaised: false,
    );

    final roomIndex = _rooms.indexWhere((item) => item.id == roomId);

    if (roomIndex < 0) {
      return false;
    }

    final updatedRoom = room.copyWith(
      hostId: incomingHost.userId,
      hostName: incomingHost.name,
    );

    _rooms[roomIndex] = updatedRoom;

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(
      _firebase.updateRoomHost(
        roomId: roomId,
        hostId: incomingHost.userId,
        hostName: incomingHost.name,
      ),
    );

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: currentHostId,
        role: VoiceRoomRole.admin,
        muted: false,
        handRaised: false,
      ),
    );

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: newHostId,
        role: VoiceRoomRole.owner,
        muted: false,
        handRaised: false,
      ),
    );

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  /// Handles an unexpected participant disconnect.
  ///
  /// If the disconnected participant is the host, ownership is
  /// transferred to the strongest available room authority.
  /// If no suitable authority exists, the room is safely ended.
  bool handleParticipantDisconnect({
    required String roomId,
    required String userId,
  }) {
    final room = find(roomId);

    if (room == null) {
      return false;
    }

    final existing = participant(roomId, userId);

    if (existing == null) {
      return false;
    }

    // Host disconnect handling.
    if (room.hostId == userId) {
      final list = _participants[roomId] ?? const <VoiceRoomParticipant>[];

      VoiceRoomParticipant? replacement;

      // Prefer admin.
      for (final person in list) {
        if (person.userId != userId && person.role == VoiceRoomRole.admin) {
          replacement = person;
          break;
        }
      }

      // Then call moderator.
      replacement ??= () {
        for (final person in list) {
          if (person.userId != userId &&
              VoiceRoomGovernanceService.instance.authority(
                    roomId: roomId,
                    userId: person.userId,
                  ) ==
                  VoiceRoomAuthority.callMod) {
            return person;
          }
        }
        return null;
      }();

      // Then speaker.
      replacement ??= () {
        for (final person in list) {
          if (person.userId != userId && person.role == VoiceRoomRole.speaker) {
            return person;
          }
        }
        return null;
      }();

      // Finally any remaining listener.
      replacement ??= () {
        for (final person in list) {
          if (person.userId != userId) {
            return person;
          }
        }
        return null;
      }();

      if (replacement != null) {
        final transferred = transferHost(
          roomId: roomId,
          currentHostId: userId,
          newHostId: replacement.userId,
        );

        if (!transferred) {
          return false;
        }
      } else {
        return endRoom(roomId);
      }
    }

    final participantsList = _participants[roomId];

    if (participantsList == null) {
      return false;
    }

    participantsList.removeWhere((person) => person.userId == userId);

    _rejectPendingSpeakRequestsForUser(roomId: roomId, userId: userId);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _notifyChange(roomId);

    unawaited(cleanupEmptyRoom(roomId: roomId));

    return true;
  }

  /// Restores a participant after a temporary connection loss.
  ///
  /// Existing participant state is preserved when available.
  /// New users are restored as listeners.
  bool reconnectParticipant({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    // Batch 7B: permanent Voice Room moderation takes precedence over
    // temporary reconnection restoration.
    if (!canRestoreParticipant(roomId: roomId, userId: userId)) {
      return false;
    }

    final list = _participants.putIfAbsent(
      roomId,
      () => <VoiceRoomParticipant>[],
    );

    final index = list.indexWhere((person) => person.userId == userId);

    VoiceRoomParticipant restored;

    if (index >= 0) {
      restored = list[index].copyWith(
        name: userName.trim().isEmpty ? list[index].name : userName.trim(),
      );

      list[index] = restored;
    } else {
      restored = VoiceRoomParticipant(
        userId: userId,
        name: userName.trim(),
        role: VoiceRoomRole.listener,
        muted: true,
        joinedAt: DateTime.now(),
      );

      list.add(restored);
    }

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(
      _firebase.updateParticipant(roomId: roomId, participant: restored),
    );

    _notifyChange(roomId);

    return true;
  }

  /// Ends rooms that no longer contain any participants.
  ///
  /// This method intentionally does not remove the room object;
  /// ending the room preserves lifecycle history and lets remote
  /// listeners receive the ended status.
  Future<bool> cleanupEmptyRoom({required String roomId}) async {
    final room = find(roomId);

    if (room == null) {
      return false;
    }

    if (room.status != VoiceRoomStatus.live) {
      return false;
    }

    final list = _participants[roomId];

    if (list != null && list.isNotEmpty) {
      return false;
    }

    return endRoom(roomId);
  }

  // ==========================================================
  // Phase 5 — Batch 7B
  // Persistent Voice Room Governance Enforcement
  // ==========================================================

  /// Returns whether [userId] is permanently banned from the Voice Room.
  bool isVoiceRoomBanned({required String roomId, required String userId}) {
    return VoiceRoomGovernanceService.instance
        .moderationProfile(roomId: roomId, userId: userId)
        .isBanned;
  }

  /// Returns whether [userId] has been permanently revoked from the Voice Room.
  bool isVoiceRoomRevoked({required String roomId, required String userId}) {
    return VoiceRoomGovernanceService.instance
        .moderationProfile(roomId: roomId, userId: userId)
        .isRevoked;
  }

  /// Permanent moderation restrictions take precedence over all
  /// temporary live-session permissions.
  bool canEnterVoiceRoom({required String roomId, required String userId}) {
    final governance = VoiceRoomGovernanceService.instance;

    final profile = governance.moderationProfile(
      roomId: roomId,
      userId: userId,
    );

    return !profile.isBanned && !profile.isRevoked;
  }

  /// Removes a participant from the active Voice Room session when permanent
  /// moderation changes require immediate enforcement.
  bool enforcePermanentModeration({
    required String roomId,
    required String userId,
  }) {
    if (canEnterVoiceRoom(roomId: roomId, userId: userId)) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == userId);

    if (index < 0) {
      return false;
    }

    list.removeAt(index);

    _rejectPendingSpeakRequestsForUser(roomId: roomId, userId: userId);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _notifyChange(roomId);

    _evaluateEmptyRoomCleanup(roomId);

    return true;
  }

  /// Enforces all currently active permanent moderation restrictions.
  ///
  /// This is safe to call after governance changes or when a Voice Room is
  /// restored from Firebase.
  void enforceVoiceRoomModeration(String roomId) {
    final list = List<VoiceRoomParticipant>.from(
      _participants[roomId] ?? const <VoiceRoomParticipant>[],
    );

    for (final participant in list) {
      enforcePermanentModeration(roomId: roomId, userId: participant.userId);
    }
  }

  /// Batch 7B safe participant entry gate.
  ///
  /// A permanently banned or revoked user cannot be restored into a live
  /// Voice Room through reconnect flows.
  bool canRestoreParticipant({required String roomId, required String userId}) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    return canEnterVoiceRoom(roomId: roomId, userId: userId);
  }

  /// Performs lifecycle cleanup after a Voice Room has ended.
  ///
  /// Runtime state is cleared locally after remote end propagation
  /// has been requested. Subscription ownership remains managed by
  /// dispose(), preventing accidental cancellation of shared streams.
  Future<void> dispose() {
    return _disposeFuture ??= _disposeInternal();
  }

  Future<void> _disposeInternal() async {
    // Disposal is terminal because the broadcast controllers are closed.
    _disposed = true;
    _pendingRoomCreations.clear();

    await _liveRoomsSubscription?.cancel();
    _liveRoomsSubscription = null;

    for (final timer in _emptyRoomCleanupTimers.values) {
      timer.cancel();
    }

    _emptyRoomCleanupTimers.clear();
    _emptyRoomDetectedAt.clear();

    for (final subscription in _participantSubscriptions.values) {
      await subscription.cancel();
    }

    for (final subscription in _messageSubscriptions.values) {
      await subscription.cancel();
    }

    for (final subscription in _requestSubscriptions.values) {
      await subscription.cancel();
    }

    for (final subscription in _membershipSubscriptions.values) {
      await subscription.cancel();
    }

    _participantSubscriptions.clear();
    _messageSubscriptions.clear();
    _requestSubscriptions.clear();
    _membershipSubscriptions.clear();
    _memberships.clear();

    _disconnectedRooms.clear();
    _disconnectedAt.clear();

    await _firebase.dispose();

    if (!_roomsController.isClosed) {
      await _roomsController.close();
    }

    if (!_changesController.isClosed) {
      await _changesController.close();
    }

    _started = false;
  }

  // ===== BATCH 5.1.1 FIREBASE REAL-TIME CIRCLE BRIDGE =====

  /// Creates the Voice Room in Firebase while preserving the existing
  /// synchronous local Voice Room API.
  Future<void> persistVoiceRoom({
    required VoiceRoom room,
    required VoiceRoomParticipant host,
  }) async {
    await _firebase.createRoom(room, <VoiceRoomParticipant>[host]);
  }

  /// Global live Voice Room stream.
  ///
  /// Voice Rooms are intentionally global, allowing users from different
  /// cities and countries to discover the same active Voice Room.
  Stream<List<VoiceRoom>> watchGlobalLiveVoiceRooms() {
    return _firebase.watchLiveRooms();
  }

  Stream<VoiceRoom?> watchRemoteVoiceRoom(String roomId) {
    return _firebase.watchRoom(roomId);
  }

  Stream<List<VoiceRoomParticipant>> watchRemoteParticipants(String roomId) {
    return _firebase.watchParticipants(roomId);
  }

  Stream<List<VoiceRoomChatMessage>> watchRemoteMessages(String roomId) {
    return _firebase.watchMessages(roomId);
  }

  Stream<List<VoiceRoomSpeakRequest>> watchRemoteSpeakRequests(String roomId) {
    return _firebase.watchSpeakRequests(roomId);
  }

  Future<void> syncParticipantToFirebase({
    required String roomId,
    required VoiceRoomParticipant participant,
  }) async {
    await _firebase.joinParticipant(roomId: roomId, participant: participant);
  }

  Future<void> removeRemoteParticipant({
    required String roomId,
    required String userId,
  }) async {
    await _firebase.leaveParticipant(roomId: roomId, userId: userId);
  }

  Future<void> syncParticipantRoleToFirebase({
    required String roomId,
    required String userId,
    required VoiceRoomRole role,
    bool? muted,
    bool handRaised = false,
  }) async {
    await _firebase.setParticipantRole(
      roomId: roomId,
      userId: userId,
      role: role,
      muted: muted,
      handRaised: handRaised,
    );
  }

  Future<void> syncMuteToFirebase({
    required String roomId,
    required String userId,
    required bool muted,
  }) async {
    await _firebase.setMuted(roomId: roomId, userId: userId, muted: muted);
  }

  Future<void> syncHandRaiseToFirebase({
    required String roomId,
    required String userId,
    required bool handRaised,
  }) async {
    await _firebase.setHandRaised(
      roomId: roomId,
      userId: userId,
      handRaised: handRaised,
    );
  }

  Future<void> syncSpeakRequestToFirebase(VoiceRoomSpeakRequest request) async {
    await _firebase.createSpeakRequest(request);
  }

  Future<void> updateRemoteSpeakRequest(VoiceRoomSpeakRequest request) async {
    await _firebase.updateSpeakRequest(request);
  }

  Future<void> syncMessageToFirebase(VoiceRoomChatMessage message) async {
    await _firebase.sendMessage(message);
  }

  Future<void> syncMessageUpdateToFirebase(VoiceRoomChatMessage message) async {
    await _firebase.updateMessage(message);
  }

  Future<void> toggleRemoteReaction({
    required String roomId,
    required String messageId,
    required String userId,
    required String emoji,
  }) async {
    await _firebase.toggleReaction(
      roomId: roomId,
      messageId: messageId,
      userId: userId,
      emoji: emoji,
    );
  }

  Future<void> closeVoiceRoomRemotely(String roomId) async {
    await _firebase.closeRoom(roomId);
  }

  Future<void> updateVoiceRoomRemotely(VoiceRoom room) async {
    await _firebase.updateRoom(room);
  }

  Future<VoiceRoom?> fetchRemoteVoiceRoom(String roomId) {
    return _firebase.fetchRoom(roomId);
  }

  // ==============================================================

  /// Batch 5 compatibility lifecycle hook.
  ///
  /// Call Mod assignments are session-only and are cleared when
  /// the current Voice Room session ends.

  // ==========================================================
  // Batch 5 — Voice Room session moderation compatibility
  // ==========================================================

  Future<void> clearVoiceRoomSessionModerators({required String roomId}) async {
    await VoiceRoomBatch5Runtime.instance.endSession(roomId: roomId);
  }

  // ==========================================================
  // Batch 6 — Live moderation authorization & safety runtime
  // ==========================================================

  /// Returns whether [userId] currently has live session moderation authority.
  ///
  /// Moderation authority is intentionally session-based. Persistent Voice Room
  /// membership alone never grants microphone or participant control.
  bool canModerate({required String roomId, required String userId}) {
    final person = participant(roomId, userId);

    if (person == null) {
      return false;
    }

    return person.role == VoiceRoomRole.owner ||
        person.role == VoiceRoomRole.admin ||
        person.role == VoiceRoomRole.callMod;
  }

  /// Returns whether [actorId] can manage another participant's panel state.
  ///
  /// Owners can manage everyone except themselves through this moderation path.
  /// Admins and Call Mods cannot override Owners.

  /// Moderation-safe microphone control.
  ///
  /// Listeners remain muted because audience users do not own a live microphone
  /// slot. Moderators can force speakers and session moderators back to muted.
  bool setParticipantMutedByModerator({
    required String roomId,
    required String actorId,
    required String targetUserId,
    required bool muted,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == targetUserId);

    if (index < 0) {
      return false;
    }

    final existing = list[index];

    if (existing.role == VoiceRoomRole.listener && !muted) {
      return false;
    }

    final updated = existing.copyWith(muted: muted);
    list[index] = updated;

    unawaited(
      _firebase.setMuted(roomId: roomId, userId: targetUserId, muted: muted),
    );

    _notifyChange(roomId);

    return true;
  }

  /// Moderation-safe removal from the active speaking panel.
  bool moveParticipantToListenerByModerator({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    final list = _participants[roomId];

    if (list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == targetUserId);

    if (index < 0) {
      return false;
    }

    final existing = list[index];

    if (existing.role == VoiceRoomRole.listener ||
        existing.role == VoiceRoomRole.owner) {
      return false;
    }

    final updated = existing.copyWith(
      role: VoiceRoomRole.listener,
      muted: true,
      handRaised: false,
    );

    list[index] = updated;

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(
      _firebase.setParticipantRole(
        roomId: roomId,
        userId: targetUserId,
        role: VoiceRoomRole.listener,
        muted: true,
        handRaised: false,
      ),
    );

    _notifyChange(roomId);

    return true;
  }

  /// Moderation-safe participant removal from the live Voice Room session.
  ///
  /// This removes only the current live session presence. It does not delete
  /// the user's Voice Room membership or permanent account relationship.
  bool removeParticipantByModerator({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    )) {
      return false;
    }

    final currentRoom = find(roomId);
    final list = _participants[roomId];

    if (currentRoom == null || list == null) {
      return false;
    }

    final index = list.indexWhere((person) => person.userId == targetUserId);

    if (index < 0) {
      return false;
    }

    final target = list[index];

    if (target.role == VoiceRoomRole.owner) {
      return false;
    }

    list.removeAt(index);

    _rejectPendingSpeakRequestsForUser(roomId: roomId, userId: targetUserId);

    // Batch 6: prevent immediate re-entry into the same live session.
    // This remains session-only and is cleared when the Voice Room ends.
    VoiceRoomSafetyRuntime.instance.removeFromSession(
      roomId: roomId,
      userId: targetUserId,
    );

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, targetUserId));

    _evaluateEmptyRoomCleanup(roomId);
    _notifyChange(roomId);

    return true;
  }

  Future<bool> canUserUsePanel({
    required String roomId,
    required String userId,
    bool explicitlyInvited = false,
  }) async {
    final safetyRuntime = VoiceRoomSafetyRuntime.instance;

    if (!safetyRuntime.canRequestPanel(roomId: roomId, userId: userId)) {
      return false;
    }

    final moderationState = await VoiceRoomBatch5Runtime.instance
        .moderationStatus(roomId: roomId, userId: userId);

    return VoiceRoomBatch5Runtime.instance.canRequestPanel(
      moderationState: moderationState,
      explicitlyInvited: explicitlyInvited,
    );
  }

  // ==========================================================
  // Batch 6 — Live moderation safety controls
  // ==========================================================

  bool isSessionRemoved({required String roomId, required String userId}) {
    return VoiceRoomSafetyRuntime.instance.isRemoved(
      roomId: roomId,
      userId: userId,
    );
  }

  bool isPanelRestricted({required String roomId, required String userId}) {
    return VoiceRoomSafetyRuntime.instance.isPanelRestricted(
      roomId: roomId,
      userId: userId,
    );
  }

  bool isSpeakingRestricted({required String roomId, required String userId}) {
    return VoiceRoomSafetyRuntime.instance.isSpeakingRestricted(
      roomId: roomId,
      userId: userId,
    );
  }

  bool restrictParticipantPanel({
    required String roomId,
    required String actorId,
    required String userId,
    String? reason,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: userId,
    )) {
      return false;
    }

    final person = participant(roomId, userId);

    if (person == null || person.role == VoiceRoomRole.owner) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.restrictPanel(
      roomId: roomId,
      userId: userId,
      reason: reason,
    );

    if (person.role != VoiceRoomRole.listener) {
      moveToListener(roomId: roomId, userId: userId);
    }

    _notifyChange(roomId);
    return true;
  }

  bool restoreParticipantPanel({
    required String roomId,
    required String actorId,
    required String userId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: userId,
    )) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.restorePanel(
      roomId: roomId,
      userId: userId,
    );

    _notifyChange(roomId);
    return true;
  }

  bool restrictParticipantSpeaking({
    required String roomId,
    required String actorId,
    required String userId,
    String? reason,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: userId,
    )) {
      return false;
    }

    final person = participant(roomId, userId);

    if (person == null || person.role == VoiceRoomRole.owner) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.restrictSpeaking(
      roomId: roomId,
      userId: userId,
      reason: reason,
    );

    if (person.role != VoiceRoomRole.listener) {
      moveToListener(roomId: roomId, userId: userId);
    }

    _notifyChange(roomId);
    return true;
  }

  bool restoreParticipantSpeaking({
    required String roomId,
    required String actorId,
    required String userId,
  }) {
    if (!canModerateParticipant(
      roomId: roomId,
      actorId: actorId,
      targetUserId: userId,
    )) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.restoreSpeaking(
      roomId: roomId,
      userId: userId,
    );

    _notifyChange(roomId);
    return true;
  }

  bool restoreRemovedParticipant({
    required String roomId,
    required String actorId,
    required String userId,
  }) {
    if (!canModerate(roomId: roomId, userId: actorId)) {
      return false;
    }

    VoiceRoomSafetyRuntime.instance.restoreToSession(
      roomId: roomId,
      userId: userId,
    );

    _notifyChange(roomId);
    return true;
  }

  void clearVoiceRoomSessionSafety({required String roomId}) {
    VoiceRoomSafetyRuntime.instance.endSession(roomId: roomId);
  }
}
