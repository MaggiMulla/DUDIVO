import 'dart:async';
import '../models/circle_membership.dart';
import '../models/circle_membership_request.dart';
import '../models/voice_room.dart';
import '../models/voice_room_speak_request.dart';
import 'firebase_voice_room_service.dart';
import '../models/pulse_item.dart';
import 'pulse_service.dart';
import 'circle_batch5_runtime.dart';
import 'circle_batch6_safety_runtime.dart';
import '../models/circle_governance.dart';
import 'circle_governance_service.dart';

String formatCircleJoinTime(DateTime joinedAt, {DateTime? now}) {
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

/// Main Circle state engine.
///
/// Existing UI remains compatible with the synchronous API while Firebase
/// operations are mirrored asynchronously in the background.
///
/// Local state is immediately updated for responsive UI, then synchronised
/// with Firebase RTDB so users on other devices receive the same state.

class VoiceRoomService {
  VoiceRoomService._();

  static final VoiceRoomService instance = VoiceRoomService._();

  final FirebaseVoiceRoomService _firebase = FirebaseVoiceRoomService.instance;

  final List<VoiceRoom> _rooms = [];

  final Map<String, List<VoiceRoomParticipant>> _participants = {};

  final Map<String, List<VoiceRoomChatMessage>> _messages = {};

  final Map<String, List<VoiceRoomSpeakRequest>> _requests = {};

  // Persistent Circle relationships.
  // Live participation and Circle belonging are separate concepts.
  final Map<String, Map<String, CircleMembership>> _memberships = {};

  final Map<String, Map<String, CircleMembershipRequest>> _membershipRequests =
      {};

  final Map<String, Set<String>> _circleInvitations = {};

  /// Active local presence timers. Key = roomId::userId.
  final Map<String, DateTime> _circlePresenceStarted = {};

  final StreamController<List<VoiceRoom>> _roomsController =
      StreamController<List<VoiceRoom>>.broadcast();

  final StreamController<String> _changesController =
      StreamController<String>.broadcast();

  bool _started = false;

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

  final Map<String, StreamSubscription<List<CircleMembership>>>
  _membershipSubscriptions = {};

  Stream<List<VoiceRoom>> get roomsStream => _roomsController.stream;

  Stream<String> get changes => _changesController.stream;

  List<VoiceRoom> get allRooms {
    _ensureStarted();

    final rooms = _rooms.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(rooms);
  }

  List<VoiceRoom> get liveRooms {
    _ensureStarted();

    final rooms = _rooms
        .where((room) => room.status == VoiceRoomStatus.live)
        .toList();

    rooms.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return List.unmodifiable(rooms);
  }

  Future<void> start() async {
    if (_started) {
      return;
    }

    _started = true;

    await _firebase.start();

    _firebase.allRoomsStream().listen(_mergeRemoteRooms, onError: (_, _) {});
  }

  void _ensureStarted() {
    if (_started) {
      return;
    }

    unawaited(start());
  }

  void _mergeRemoteRooms(List<VoiceRoom> remoteRooms) {
    final remoteIds = remoteRooms.map((room) => room.id).toSet();

    _rooms.removeWhere(
      (room) =>
          !remoteIds.contains(room.id) && room.status == VoiceRoomStatus.live,
    );

    for (final remoteRoom in remoteRooms) {
      final index = _rooms.indexWhere((room) => room.id == remoteRoom.id);

      if (index >= 0) {
        _rooms[index] = remoteRoom;
      } else {
        _rooms.add(remoteRoom);
      }

      if (remoteRoom.status == VoiceRoomStatus.live) {
        _listenToRoom(remoteRoom.id);
      }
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
    // an abandoned Circle. Batch 3 owns reconnection recovery.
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
            final mapped = <String, CircleMembership>{};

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

  /// Resolves people who have a meaningful relationship with a Circle.
  ///
  /// This intentionally combines:
  /// - persistent Circle relationships
  /// - Circle Team
  /// - currently active participants
  ///
  /// A Set prevents duplicate recipient delivery.

  /// Resolves everyone meaningfully connected to a Circle.
  ///
  /// Includes persistent Circle relationships, Circle Team members,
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

  void _pulseCircleCreated(VoiceRoom room) {
    // Personal activity for the host.
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'Your Circle is live',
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

    // Social delivery for people already connected to this Circle.
    final recipients = _circlePulseRecipients(room.id);

    if (recipients.isNotEmpty) {
      unawaited(
        PulseService.instance.addForUsers(
          userIds: recipients,
          type: PulseType.circle,
          title: '${room.title} is live',
          message:
              '${room.hostName} opened the Circle. Join the conversation when you feel like it.',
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

  void _pulseCircleJoined({
    required VoiceRoom room,
    required String userId,
    required String userName,
  }) {
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'You found a live Circle',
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
        title: 'Your voice joined the Circle',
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

  void _pulseCircleClosed(VoiceRoom room) {
    // Personal activity for the host.
    unawaited(
      PulseService.instance.add(
        type: PulseType.circle,
        title: 'Circle ended',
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

    // Notify people connected to the Circle.
    final recipients = _circlePulseRecipients(room.id);

    if (recipients.isNotEmpty) {
      unawaited(
        PulseService.instance.addForUsers(
          userIds: recipients,
          type: PulseType.circle,
          title: '${room.title} wrapped up',
          message:
              'The live conversation has ended. The Circle will be here again.',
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
  // PUBLIC CIRCLE MEMBERSHIP REQUESTS / INVITATIONS
  // ============================================================

  bool membershipRequestsEnabled(String roomId) {
    final room = find(roomId);

    if (room == null || room.isPrivate) {
      return false;
    }

    return room.membershipMode == CircleMembershipMode.gravityAndRequests;
  }

  bool canManageMembershipRequests({
    required String roomId,
    required String userId,
  }) {
    final room = find(roomId);

    if (room == null || room.isPrivate) {
      return false;
    }

    final role = room.roleFor(userId);

    return role == VoiceRoomRole.owner || role == VoiceRoomRole.admin;
  }

  bool hasPendingMembershipRequest({
    required String roomId,
    required String userId,
  }) {
    return _membershipRequests[roomId]?[userId]?.isPending == true;
  }

  bool hasCircleInvitation({required String roomId, required String userId}) {
    return _circleInvitations[roomId]?.contains(userId) == true;
  }

  bool shouldShowClaimYourPlace({
    required String roomId,
    required String userId,
  }) {
    final currentMembership = membership(roomId, userId);

    if (currentMembership?.isMember == true ||
        currentMembership?.isCircleTeam == true) {
      return false;
    }

    return hasCircleInvitation(roomId: roomId, userId: userId) ||
        shouldOfferClaimYourPlace(roomId: roomId, userId: userId);
  }

  bool requestMembership({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final room = find(roomId);

    if (room == null ||
        room.isPrivate ||
        room.membershipMode != CircleMembershipMode.gravityAndRequests) {
      return false;
    }

    if (canEnterCircle(roomId: roomId, userId: userId) == false) {
      return false;
    }

    final existing = membership(roomId, userId);

    if (existing?.isMember == true || existing?.isCircleTeam == true) {
      return false;
    }

    if (hasCircleInvitation(roomId: roomId, userId: userId)) {
      return false;
    }

    if (hasPendingMembershipRequest(roomId: roomId, userId: userId)) {
      return false;
    }

    final request = CircleMembershipRequest(
      id: '${roomId}_$userId',
      roomId: roomId,
      userId: userId,
      userName: userName,
      createdAt: DateTime.now(),
    );

    _membershipRequests.putIfAbsent(
      roomId,
      () => <String, CircleMembershipRequest>{},
    )[userId] = request;

    unawaited(_firebase.upsertMembershipRequest(request));
    _notifyChange(roomId);

    return true;
  }

  List<CircleMembershipRequest> membershipRequests(String roomId) {
    return List.unmodifiable(
      (_membershipRequests[roomId]?.values.toList() ??
            <CircleMembershipRequest>[])
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
    );
  }

  bool reviewMembershipRequest({
    required String roomId,
    required String targetUserId,
    required String actorId,
    required bool approve,
  }) {
    if (!canManageMembershipRequests(roomId: roomId, userId: actorId)) {
      return false;
    }

    final request = _membershipRequests[roomId]?[targetUserId];

    if (request == null || !request.isPending) {
      return false;
    }

    if (approve) {
      final claimed = claimYourPlace(
        roomId: roomId,
        userId: request.userId,
        userName: request.userName,
      );

      if (!claimed) {
        return false;
      }
    }

    final reviewed = request.copyWith(
      status: approve
          ? CircleMembershipRequestStatus.approved
          : CircleMembershipRequestStatus.rejected,
      reviewedAt: DateTime.now(),
      reviewedById: actorId,
    );

    _membershipRequests[roomId]![targetUserId] = reviewed;

    unawaited(_firebase.updateMembershipRequest(reviewed));
    _notifyChange(roomId);

    return true;
  }

  bool inviteUserToClaimPlace({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    final room = find(roomId);

    if (room == null || room.isPrivate) {
      return false;
    }

    final actorRole = room.roleFor(actorId);

    if (actorRole != VoiceRoomRole.owner && actorRole != VoiceRoomRole.admin) {
      return false;
    }

    final existing = membership(roomId, targetUserId);

    if (existing?.isMember == true || existing?.isCircleTeam == true) {
      return false;
    }

    _circleInvitations.putIfAbsent(roomId, () => <String>{}).add(targetUserId);

    unawaited(
      _firebase.setMembershipInvitation(
        roomId: roomId,
        userId: targetUserId,
        invitedById: actorId,
      ),
    );

    _notifyChange(roomId);
    return true;
  }

  bool claimInvitedPlace({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    if (!hasCircleInvitation(roomId: roomId, userId: userId)) {
      return false;
    }

    final claimed = claimYourPlace(
      roomId: roomId,
      userId: userId,
      userName: userName,
    );

    if (!claimed) {
      return false;
    }

    _circleInvitations[roomId]?.remove(userId);

    unawaited(
      _firebase.removeMembershipInvitation(roomId: roomId, userId: userId),
    );

    _notifyChange(roomId);
    return true;
  }

  // ============================================================
  // CIRCLE PRESENCE / TIME SPENT
  // ============================================================

  String _presenceKey(String roomId, String userId) => '$roomId::$userId';

  void startCirclePresence({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    if (userId.isEmpty) return;

    _presenceKey(roomId, userId);

    final key = _presenceKey(roomId, userId);

    if (_circlePresenceStarted.containsKey(key)) {
      return;
    }

    _circlePresenceStarted[key] = DateTime.now();

    unawaited(
      _ensureRelationship(roomId: roomId, userId: userId, userName: userName),
    );
  }

  Future<void> endCirclePresence({
    required String roomId,
    required String userId,
  }) async {
    final key = _presenceKey(roomId, userId);
    final started = _circlePresenceStarted.remove(key);

    if (started == null) {
      return;
    }

    final seconds = DateTime.now().difference(started).inSeconds;

    if (seconds <= 0) {
      return;
    }

    final existing = membership(roomId, userId);

    if (existing == null) {
      return;
    }

    final updated = existing.copyWith(
      lastActiveAt: DateTime.now(),
      timeSpentSeconds: existing.timeSpentSeconds + seconds,
    );

    _storeMembership(updated);
    _notifyChange(roomId);
  }

  int timeSpentSeconds({required String roomId, required String userId}) {
    final currentMembership = membership(roomId, userId);

    if (currentMembership == null) {
      return 0;
    }

    var seconds = currentMembership.timeSpentSeconds;

    final started = _circlePresenceStarted[_presenceKey(roomId, userId)];

    if (started != null) {
      seconds += DateTime.now().difference(started).inSeconds;
    }

    return seconds;
  }

  String formattedCircleTime({required String roomId, required String userId}) {
    final seconds = timeSpentSeconds(roomId: roomId, userId: userId);

    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) {
      return '$hours hr ${minutes.toString().padLeft(2, '0')} min';
    }

    return '$minutes min';
  }

  // ============================================================
  // DUDIVO CIRCLE RELATIONSHIP ENGINE
  // ============================================================
  //
  // 👀 Visitor
  // 🫧 Familiar
  // 🪐 Regular
  // ❤️ Member
  // 🛡️ Circle Team
  //
  // This intentionally replaces the traditional "Join Club" model.
  // Relationships evolve naturally through participation, while
  // becoming a Member remains an explicit personal choice.

  /// Persistent Circle relationships.
  ///
  /// A user without a stored relationship is considered a Visitor.
  List<CircleMembership> memberships(String roomId) {
    _ensureStarted();

    final items = (_memberships[roomId] ?? const <String, CircleMembership>{})
        .values
        .toList();

    items.sort((a, b) => a.connectedAt.compareTo(b.connectedAt));

    return List.unmodifiable(items);
  }

  CircleMembership? membership(String roomId, String userId) {
    _ensureStarted();
    return _memberships[roomId]?[userId];
  }

  /// Returns the relationship level.
  ///
  /// Users without a persistent relationship are Visitors.
  CircleMembershipLevel relationshipLevelFor(String roomId, String userId) {
    final room = find(roomId);

    if (room != null) {
      final voiceRole = room.roleFor(userId);

      if (voiceRole == VoiceRoomRole.owner ||
          voiceRole == VoiceRoomRole.admin ||
          voiceRole == VoiceRoomRole.callMod) {
        return CircleMembershipLevel.circleTeam;
      }
    }

    return membership(roomId, userId)?.level ?? CircleMembershipLevel.visitor;
  }

  String relationshipLabelFor(String roomId, String userId) {
    final level = relationshipLevelFor(roomId, userId);

    switch (level) {
      case CircleMembershipLevel.visitor:
        return '👀 Visitor';
      case CircleMembershipLevel.familiar:
        return '🫧 Familiar';
      case CircleMembershipLevel.regular:
        return '🪐 Regular';
      case CircleMembershipLevel.member:
        return '❤️ Member';
      case CircleMembershipLevel.circleTeam:
        return '🛡️ Circle Team';
    }
  }

  bool isCircleMember(String roomId, String userId) {
    return membership(roomId, userId)?.isMember ?? false;
  }

  int membershipCount(String roomId) {
    return _memberships[roomId]?.length ?? 0;
  }

  Stream<List<CircleMembership>> membershipsStream(String roomId) {
    return _firebase.membershipsStream(roomId);
  }

  /// Creates or refreshes a persistent Circle relationship.
  ///
  /// The first meaningful interaction moves a person beyond Visitor.
  Future<CircleMembership> _ensureRelationship({
    required String roomId,
    required String userId,
    required String userName,
  }) async {
    final now = DateTime.now();

    final roomMemberships = _memberships.putIfAbsent(
      roomId,
      () => <String, CircleMembership>{},
    );

    final existing = roomMemberships[userId];

    if (existing != null) {
      final updated = existing.copyWith(userName: userName, lastActiveAt: now);

      roomMemberships[userId] = updated;
      unawaited(_firebase.updateMembership(updated));

      return updated;
    }

    final created = CircleMembership(
      roomId: roomId,
      userId: userId,
      userName: userName,
      level: CircleMembershipLevel.familiar,
      connectedAt: now,
      lastActiveAt: now,
    );

    roomMemberships[userId] = created;
    unawaited(_firebase.upsertMembership(created));

    return created;
  }

  /// Records a live Circle session.
  Future<void> recordCircleSession({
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
      () => <String, CircleMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// Records meaningful Circle chat participation.
  Future<void> recordCircleMessage({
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
      () => <String, CircleMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// Records voice-panel participation.
  Future<void> recordCircleSpeaking({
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
      () => <String, CircleMembership>{},
    )[userId] = updated;

    unawaited(_firebase.updateMembership(updated));
    _notifyChange(roomId);
  }

  /// ❤️ Explicit belonging.
  ///
  /// This is intentionally NOT automatic.
  /// Familiar and Regular are earned organically, while Member means:
  /// "I personally choose to belong to this Circle."
  Future<bool> chooseCircleMembership({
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
      level: CircleMembershipLevel.member,
      lastActiveAt: DateTime.now(),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, CircleMembership>{},
    )[userId] = updated;

    await _firebase.updateMembership(updated);

    _notifyChange(roomId);
    return true;
  }

  /// Removes only explicit belonging.
  ///
  /// Organic participation history remains, so a user can return to
  /// Familiar/Regular instead of becoming an anonymous stranger again.
  Future<bool> leaveCircleMembership({
    required String roomId,
    required String userId,
  }) async {
    final current = membership(roomId, userId);

    if (current == null || !current.isMember) {
      return false;
    }

    final updated = _evaluateRelationship(
      current.copyWith(
        level: CircleMembershipLevel.familiar,
        lastActiveAt: DateTime.now(),
      ),
    );

    _memberships.putIfAbsent(
      roomId,
      () => <String, CircleMembership>{},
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
  CircleMembership _evaluateRelationship(CircleMembership membership) {
    if (membership.isMember ||
        membership.level == CircleMembershipLevel.member) {
      return membership.copyWith(level: CircleMembershipLevel.member);
    }

    final becomesRegular =
        membership.sessionsJoined >= 5 ||
        membership.messagesSent >= 20 ||
        membership.speakingSessions >= 3;

    if (becomesRegular) {
      return membership.copyWith(level: CircleMembershipLevel.regular);
    }

    return membership.copyWith(level: CircleMembershipLevel.familiar);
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

    unawaited(_firebase.createRoom(find(roomId)!));

    unawaited(_firebase.upsertParticipant(roomId, owner));

    _notifyRooms();
    _notifyChange(roomId);

    final createdRoom = find(roomId)!;
    _pulseCircleCreated(createdRoom);

    return createdRoom;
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

    if (!CircleBatch6SafetyRuntime.instance.canJoin(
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

    _recordCircleVisit(roomId: roomId, userId: userId, userName: userName);

    final joinedRoom = find(roomId);
    if (joinedRoom != null) {
      _pulseCircleJoined(room: joinedRoom, userId: userId, userName: userName);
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
  /// Circle membership or permanent identity.
  bool canModerateParticipant({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    return CircleGovernanceService.instance.canModerateUser(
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

    final governance = CircleGovernanceService.instance;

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

    if (targetAuthority == CircleAuthority.normal) {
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

    _syncRoomCounts(roomId, pushRemote: true);
    _notifyChange(roomId);

    return true;
  }

  bool enterLiveCircleSession({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    _ensureStarted();

    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    if (!canEnterCircle(roomId: roomId, userId: userId)) {
      return false;
    }

    return joinAsListener(roomId: roomId, userId: userId, userName: userName);
  }

  bool exitLiveCircleSession({required String roomId, required String userId}) {
    return leave(roomId: roomId, userId: userId);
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

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index >= 0) {
      _rooms[index] = currentRoom.copyWith(status: VoiceRoomStatus.ended);
    }

    final closingRoom = find(roomId);
    if (closingRoom != null) {
      _pulseCircleClosed(closingRoom);
    }

    unawaited(_firebase.endRoom(roomId));

    // Batch 3: clear disconnect/reconnection runtime state.
    _clearRoomRuntimeState(roomId);

    // Batch 6: live safety restrictions are session-scoped.
    CircleBatch6SafetyRuntime.instance.endSession(roomId: roomId);

    // Room listeners are no longer needed after permanent closure.
    unawaited(_disposeRoomSubscriptions(roomId));

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  bool closeCircle({required String roomId, required String userId}) {
    final currentRoom = find(roomId);

    if (currentRoom == null || !currentRoom.canEndCircle(userId)) {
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
    );

    _notifyChange(roomId);

    return true;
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

    if (!CircleBatch6SafetyRuntime.instance.canSpeak(
      roomId: roomId,
      userId: userId,
    )) {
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

    requests.add(request);

    final people = _participants[roomId];

    if (people == null) {
      return false;
    }

    final index = people.indexWhere((item) => item.userId == userId);

    if (index < 0) {
      return false;
    }

    final updatedParticipant = people[index].copyWith(handRaised: true);

    people[index] = updatedParticipant;

    unawaited(_firebase.createSpeakRequest(request));

    unawaited(
      _firebase.updateParticipant(
        roomId: roomId,
        participant: updatedParticipant,
      ),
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

  bool approveSpeaker({required String roomId, required String userId}) {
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

    final safetyRuntime = CircleBatch6SafetyRuntime.instance;

    if (!safetyRuntime.canRequestPanel(roomId: roomId, userId: userId) ||
        !safetyRuntime.canSpeak(roomId: roomId, userId: userId)) {
      return false;
    }

    final updated = person.copyWith(
      role: VoiceRoomRole.speaker,
      muted: true,
      handRaised: false,
    );

    _recordCircleSpeaking(roomId: roomId, userId: userId);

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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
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
          status: VoiceRoomSpeakRequestStatus.approved,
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

    CircleBatch6SafetyRuntime.instance.removeFromSession(
      roomId: roomId,
      userId: userId,
      reason: 'Removed from the live Circle session',
    );

    list.removeAt(index);

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _notifyChange(roomId);

    return true;
  }

  /// Removes a participant completely from the current Circle session.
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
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

    _recordCircleMessage(roomId: roomId, userId: userId, userName: userName);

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

    unawaited(_firebase.updateMessage(updated));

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

    unawaited(_firebase.updateRoom(updated));

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  bool updateCircle({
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

    unawaited(_firebase.updateRoom(updated));

    _notifyRooms();
    _notifyChange(roomId);

    return true;
  }

  // ================================================================
  // CIRCLE GRAVITY + CLAIM YOUR PLACE
  // ================================================================

  /// Returns the user's remembered relationship with a Circle.
  ///
  /// If no relationship exists yet, the user is simply a Visitor.
  CircleMembership? circleConnection({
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
    final membership = circleConnection(roomId: roomId, userId: userId);

    if (membership == null ||
        membership.isMember ||
        membership.isCircleTeam ||
        membership.hasClaimedPlace) {
      return false;
    }

    // Meaningful connection threshold.
    return membership.level == CircleMembershipLevel.regular ||
        membership.visits >= 5 ||
        membership.sessionsJoined >= 5 ||
        membership.messagesSent >= 8 ||
        membership.speakingSessions >= 2;
  }

  /// Contextual emotional presentation for the UI.
  ///
  /// The UI should show this naturally, not as a permanent generic
  /// membership button.
  CircleGravityPrompt circleGravityPrompt({
    required String roomId,
    required String userId,
    required String circleName,
  }) {
    final membership = circleConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return const CircleGravityPrompt(title: '', message: '', eligible: false);
    }

    if (membership.isMember) {
      return CircleGravityPrompt(
        title: 'This Circle is with you.',
        message: 'You have a place in $circleName.',
        actionLabel: 'YOUR PLACE',
        eligible: false,
      );
    }

    if (!shouldOfferClaimYourPlace(roomId: roomId, userId: userId)) {
      return const CircleGravityPrompt(title: '', message: '', eligible: false);
    }

    if (membership.visits >= 5) {
      return CircleGravityPrompt(
        title: "You've found your way back here.",
        message:
            '$circleName has noticed you returning. '
            'This Circle feels familiar.',
        eligible: true,
      );
    }

    if (membership.speakingSessions >= 2) {
      return CircleGravityPrompt(
        title: 'Your voice belongs in this space.',
        message:
            "You've already shared moments with $circleName. "
            'Keep this Circle close.',
        eligible: true,
      );
    }

    return CircleGravityPrompt(
      title: 'You seem to like it here.',
      message:
          '$circleName has become part of your journey. '
          'Keep this Circle with you?',
      eligible: true,
    );
  }

  /// Explicit consent action.
  ///
  /// This is the ONLY path that converts a relationship into permanent
  /// Circle membership. Familiarity alone never does this.
  bool claimYourPlace({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();

    final existing = circleConnection(roomId: roomId, userId: userId);

    final membership =
        existing ??
        CircleMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          connectedAt: now,
          lastActiveAt: now,
          visits: 1,
          sessionsJoined: 1,
        );

    if (membership.isCircleTeam) {
      return false;
    }

    final story = [...membership.story];

    if (!membership.hasMilestone(CircleStoryMilestoneType.placeClaimed)) {
      story.add(
        CircleStoryMilestone(
          type: CircleStoryMilestoneType.placeClaimed,
          happenedAt: now,
        ),
      );
    }

    final claimed = membership.copyWith(
      userName: userName,
      level: CircleMembershipLevel.member,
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
  CirclePersonalPlace? personalCirclePlace({
    required String roomId,
    required String userId,
  }) {
    final membership = circleConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return null;
    }

    String title;
    String subtitle;

    if (membership.isCircleTeam) {
      title = 'Circle Team';
      subtitle = 'Helping shape this Circle';
    } else if (membership.isMember) {
      title = membership.visits <= 5
          ? 'Early Explorer'
          : membership.visits >= 25
          ? 'Circle Keeper'
          : 'Claimed Place';
      subtitle = 'A remembered part of this Circle';
    } else if (membership.isRegular) {
      title = 'Orbiting';
      subtitle = 'This Circle has become familiar';
    } else if (membership.isFamiliar) {
      title = 'Finding Your Way';
      subtitle = 'You have returned here before';
    } else {
      title = 'Exploring';
      subtitle = 'Every Circle begins with a visit';
    }

    return CirclePersonalPlace(
      title: title,
      subtitle: subtitle,
      connectionLabel: '${membership.levelEmoji} ${membership.levelLabel}',
      connectedAt: membership.connectedAt,
      claimedAt: membership.claimedAt,
      showClaimedDate: membership.showClaimedDate,
    );
  }

  /// Records a natural return to the Circle.
  void _recordCircleVisit({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    if (existing == null) {
      _storeMembership(
        CircleMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          level: CircleMembershipLevel.visitor,
          connectedAt: now,
          lastActiveAt: now,
          visits: 1,
          sessionsJoined: 1,
          story: [
            CircleStoryMilestone(
              type: CircleStoryMilestoneType.firstDiscovered,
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

  /// Records meaningful public Circle conversation.
  void _recordCircleMessage({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    final base =
        existing ??
        CircleMembership(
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
  void _recordCircleSpeaking({required String roomId, required String userId}) {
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
  CircleMembershipLevel _automaticRelationshipLevel({
    required CircleMembership existing,
    required int visits,
    required int sessionsJoined,
    required int messagesSent,
    required int speakingSessions,
  }) {
    if (existing.isCircleTeam) {
      return CircleMembershipLevel.circleTeam;
    }

    if (existing.isMember) {
      return CircleMembershipLevel.member;
    }

    final meaningfulConnection =
        visits >= 5 ||
        sessionsJoined >= 5 ||
        messagesSent >= 8 ||
        speakingSessions >= 2;

    if (meaningfulConnection) {
      return CircleMembershipLevel.regular;
    }

    final familiar =
        visits >= 2 ||
        sessionsJoined >= 2 ||
        messagesSent >= 2 ||
        speakingSessions >= 1;

    if (familiar) {
      return CircleMembershipLevel.familiar;
    }

    return CircleMembershipLevel.visitor;
  }

  /// Circle management roles automatically appear as Circle Team.
  void _markCircleTeam({
    required String roomId,
    required String userId,
    required String userName,
  }) {
    final now = DateTime.now();
    final existing = _memberships[roomId]?[userId];

    final base =
        existing ??
        CircleMembership(
          roomId: roomId,
          userId: userId,
          userName: userName,
          connectedAt: now,
          lastActiveAt: now,
          story: [
            CircleStoryMilestone(
              type: CircleStoryMilestoneType.firstDiscovered,
              happenedAt: now,
            ),
          ],
        );

    final story = [...base.story];

    if (!base.hasMilestone(CircleStoryMilestoneType.becameCircleTeam)) {
      story.add(
        CircleStoryMilestone(
          type: CircleStoryMilestoneType.becameCircleTeam,
          happenedAt: now,
        ),
      );
    }

    _storeMembership(
      base.copyWith(
        userName: userName,
        level: CircleMembershipLevel.circleTeam,
        lastActiveAt: now,
        story: story,
      ),
    );
  }

  // ================================================================
  // CIRCLE STORY + IDENTITY PRIVACY
  // ================================================================

  /// Returns Circle Story milestones.
  ///
  /// Owner visibility rules are handled by the UI/viewer context.
  List<CircleStoryMilestone> circleStory({
    required String roomId,
    required String userId,
    bool includeHidden = false,
  }) {
    final membership = circleConnection(roomId: roomId, userId: userId);

    if (membership == null) {
      return const <CircleStoryMilestone>[];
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
  /// Circle Owner override is applied by the viewer UI.
  bool setClaimedDateVisibility({
    required String roomId,
    required String userId,
    required bool visible,
  }) {
    final existing = circleConnection(roomId: roomId, userId: userId);

    if (existing == null || !existing.hasClaimedPlace) {
      return false;
    }

    _storeMembership(
      existing.copyWith(showClaimedDate: visible, lastActiveAt: DateTime.now()),
    );

    _notifyChange(roomId);
    return true;
  }

  /// Updates Circle Story visibility without deleting the milestone.
  bool setCircleStoryMilestoneVisibility({
    required String roomId,
    required String userId,
    required CircleStoryMilestoneType type,
    required bool visible,
  }) {
    final existing = circleConnection(roomId: roomId, userId: userId);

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
  void _recordCircleStoryMilestone({
    required CircleMembership membership,
    required CircleStoryMilestoneType type,
    DateTime? happenedAt,
    bool visible = true,
  }) {
    if (membership.hasMilestone(type)) {
      return;
    }

    final story = [
      ...membership.story,
      CircleStoryMilestone(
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

  void _storeMembership(CircleMembership membership) {
    _memberships.putIfAbsent(
      membership.roomId,
      () => <String, CircleMembership>{},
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
    final callModIds = <String>[];

    for (final person in people) {
      // Owner and Admin are persistent Circle Team identities.
      //
      // Call Mod is intentionally NOT included here:
      // it is a temporary permission for the current live session only.
      if (person.role == VoiceRoomRole.owner ||
          person.role == VoiceRoomRole.admin) {
        _markCircleTeam(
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
          callModIds.add(person.userId);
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
      callModIds: callModIds,
    );

    final index = _rooms.indexWhere((room) => room.id == roomId);

    if (index >= 0) {
      _rooms[index] = updated;
    }

    if (pushRemote) {
      unawaited(_firebase.updateRoom(updated));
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

  /// Marks a Circle runtime as temporarily disconnected.
  ///
  /// This does not remove participants or end the Circle. It preserves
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

  /// Transfers Circle ownership to an existing participant.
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

    unawaited(_firebase.updateRoom(updatedRoom));

    unawaited(
      _firebase.updateParticipant(
        roomId: roomId,
        participant: list[currentHostIndex],
      ),
    );

    unawaited(
      _firebase.updateParticipant(
        roomId: roomId,
        participant: list[newHostIndex],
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
          if (person.userId != userId && person.role == VoiceRoomRole.callMod) {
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

    // Batch 7B: permanent Circle moderation takes precedence over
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
  // Persistent Circle Governance Enforcement
  // ==========================================================

  /// Returns whether [userId] is permanently banned from the Circle.
  bool isCircleBanned({required String roomId, required String userId}) {
    return CircleGovernanceService.instance
        .moderationProfile(roomId: roomId, userId: userId)
        .isBanned;
  }

  /// Returns whether [userId] has been permanently revoked from the Circle.
  bool isCircleRevoked({required String roomId, required String userId}) {
    return CircleGovernanceService.instance
        .moderationProfile(roomId: roomId, userId: userId)
        .isRevoked;
  }

  /// Permanent moderation restrictions take precedence over all
  /// temporary live-session permissions.
  bool canEnterCircle({required String roomId, required String userId}) {
    final governance = CircleGovernanceService.instance;

    final profile = governance.moderationProfile(
      roomId: roomId,
      userId: userId,
    );

    return !profile.isBanned && !profile.isRevoked;
  }

  /// Removes a participant from the active Circle session when permanent
  /// moderation changes require immediate enforcement.
  bool enforcePermanentModeration({
    required String roomId,
    required String userId,
  }) {
    if (canEnterCircle(roomId: roomId, userId: userId)) {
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

    _syncRoomCounts(roomId, pushRemote: true);

    unawaited(_firebase.removeParticipant(roomId, userId));

    _notifyChange(roomId);

    _evaluateEmptyRoomCleanup(roomId);

    return true;
  }

  /// Enforces all currently active permanent moderation restrictions.
  ///
  /// This is safe to call after governance changes or when a Circle is
  /// restored from Firebase.
  void enforceCircleModeration(String roomId) {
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
  /// Circle through reconnect flows.
  bool canRestoreParticipant({required String roomId, required String userId}) {
    final room = find(roomId);

    if (room == null || room.status != VoiceRoomStatus.live) {
      return false;
    }

    return canEnterCircle(roomId: roomId, userId: userId);
  }

  /// Performs lifecycle cleanup after a Circle has ended.
  ///
  /// Runtime state is cleared locally after remote end propagation
  /// has been requested. Subscription ownership remains managed by
  /// dispose(), preventing accidental cancellation of shared streams.
  Future<void> dispose() async {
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

    await _roomsController.close();
    await _changesController.close();

    _started = false;
  }

  // ===== BATCH 5.1.1 FIREBASE REAL-TIME CIRCLE BRIDGE =====

  /// Creates the Circle in Firebase while preserving the existing
  /// synchronous local Circle API.
  Future<void> persistCircle({
    required VoiceRoom room,
    required VoiceRoomParticipant host,
  }) async {
    await _firebase.createRoom(room, <VoiceRoomParticipant>[host]);
  }

  /// Global live Circle stream.
  ///
  /// Circles are intentionally global, allowing users from different
  /// cities and countries to discover the same active Circle.
  Stream<List<VoiceRoom>> watchGlobalLiveCircles() {
    return _firebase.watchLiveRooms();
  }

  Stream<VoiceRoom?> watchRemoteCircle(String roomId) {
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
    );
    if (muted != null) {
      await _firebase.setMuted(roomId: roomId, userId: userId, muted: muted);
    }
    await _firebase.setHandRaised(
      roomId: roomId,
      userId: userId,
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

  Future<void> closeCircleRemotely(String roomId) async {
    await _firebase.closeRoom(roomId);
  }

  Future<void> updateCircleRemotely(VoiceRoom room) async {
    await _firebase.updateRoom(room);
  }

  Future<VoiceRoom?> fetchRemoteCircle(String roomId) {
    return _firebase.fetchRoom(roomId);
  }

  // ==============================================================

  /// Batch 5 compatibility lifecycle hook.
  ///
  /// Call Mod assignments are session-only and are cleared when
  /// the current Circle session ends.

  // ==========================================================
  // Batch 5 — Circle session moderation compatibility
  // ==========================================================

  Future<void> clearCircleSessionModerators({required String roomId}) async {
    await CircleBatch5Runtime.instance.endSession(roomId: roomId);
  }

  // ==========================================================
  // Batch 6 — Live moderation authorization & safety runtime
  // ==========================================================

  /// Returns whether [userId] currently has live session moderation authority.
  ///
  /// Moderation authority is intentionally session-based. Persistent Circle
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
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
      _firebase.updateParticipant(roomId: roomId, participant: updated),
    );

    _notifyChange(roomId);

    return true;
  }

  /// Moderation-safe participant removal from the live Circle session.
  ///
  /// This removes only the current live session presence. It does not delete
  /// the user's Circle membership or permanent account relationship.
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

    // Batch 6: prevent immediate re-entry into the same live session.
    // This remains session-only and is cleared when the Circle ends.
    CircleBatch6SafetyRuntime.instance.removeFromSession(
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
    final safetyRuntime = CircleBatch6SafetyRuntime.instance;

    if (!safetyRuntime.canRequestPanel(roomId: roomId, userId: userId)) {
      return false;
    }

    final moderationState = await CircleBatch5Runtime.instance.moderationStatus(
      roomId: roomId,
      userId: userId,
    );

    return CircleBatch5Runtime.instance.canRequestPanel(
      moderationState: moderationState,
      explicitlyInvited: explicitlyInvited,
    );
  }

  // ==========================================================
  // Batch 6 — Live moderation safety controls
  // ==========================================================

  bool isSessionRemoved({required String roomId, required String userId}) {
    return CircleBatch6SafetyRuntime.instance.isRemoved(
      roomId: roomId,
      userId: userId,
    );
  }

  bool isPanelRestricted({required String roomId, required String userId}) {
    return CircleBatch6SafetyRuntime.instance.isPanelRestricted(
      roomId: roomId,
      userId: userId,
    );
  }

  bool isSpeakingRestricted({required String roomId, required String userId}) {
    return CircleBatch6SafetyRuntime.instance.isSpeakingRestricted(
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

    CircleBatch6SafetyRuntime.instance.restrictPanel(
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

    CircleBatch6SafetyRuntime.instance.restorePanel(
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

    CircleBatch6SafetyRuntime.instance.restrictSpeaking(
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

    CircleBatch6SafetyRuntime.instance.restoreSpeaking(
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

    CircleBatch6SafetyRuntime.instance.restoreToSession(
      roomId: roomId,
      userId: userId,
    );

    _notifyChange(roomId);
    return true;
  }

  void clearCircleSessionSafety({required String roomId}) {
    CircleBatch6SafetyRuntime.instance.endSession(roomId: roomId);
  }
}
