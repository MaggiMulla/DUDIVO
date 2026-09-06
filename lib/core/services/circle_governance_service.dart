import '../models/circle_governance.dart';
import '../models/circle_moderation.dart'
    show CircleModerationStatus, CircleModerationActionType, CircleAppealStatus;

class CircleGovernanceService {
  CircleGovernanceService._();

  static final CircleGovernanceService instance = CircleGovernanceService._();

  final Map<String, CircleModerationProfile> _moderation = {};
  final List<CircleModerationRecord> _records = [];
  final List<CircleBanAppeal> _appeals = [];

  final Map<String, CircleAuthority> _permanentAuthorities = {};
  final Map<String, CircleAuthority> _sessionAuthorities = {};

  final Map<String, CircleStoryPrivacy> _storyPrivacy = {};

  final Map<String, List<CircleModerationRecord>> _banNotifications = {};

  String _key(String roomId, String userId) => '$roomId::$userId';

  CircleAuthority authority({required String roomId, required String userId}) {
    final key = _key(roomId, userId);

    return _permanentAuthorities[key] ??
        _sessionAuthorities[key] ??
        CircleAuthority.normal;
  }

  void setPermanentAuthority({
    required String roomId,
    required String userId,
    required CircleAuthority authority,
  }) {
    final key = _key(roomId, userId);

    if (authority == CircleAuthority.owner ||
        authority == CircleAuthority.admin) {
      _permanentAuthorities[key] = authority;
    }
  }

  bool canManagePermanentModeration({
    required String roomId,
    required String userId,
  }) {
    final role = authority(roomId: roomId, userId: userId);

    return role == CircleAuthority.owner || role == CircleAuthority.admin;
  }

  bool isOwner({required String roomId, required String userId}) {
    return authority(roomId: roomId, userId: userId) == CircleAuthority.owner;
  }

  bool canSessionModerate({required String roomId, required String userId}) {
    final role = authority(roomId: roomId, userId: userId);

    return role == CircleAuthority.owner ||
        role == CircleAuthority.admin ||
        role == CircleAuthority.callMod;
  }

  int authorityRank(CircleAuthority authority) {
    switch (authority) {
      case CircleAuthority.normal:
        return 0;
      case CircleAuthority.callMod:
        return 1;
      case CircleAuthority.admin:
        return 2;
      case CircleAuthority.owner:
        return 3;
    }
  }

  bool outranks({
    required CircleAuthority actor,
    required CircleAuthority target,
  }) {
    return authorityRank(actor) > authorityRank(target);
  }

  bool canModerateUser({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (actorId == targetUserId) {
      return false;
    }

    if (!canSessionModerate(roomId: roomId, userId: actorId)) {
      return false;
    }

    final actor = authority(roomId: roomId, userId: actorId);
    final target = authority(roomId: roomId, userId: targetUserId);

    return outranks(actor: actor, target: target);
  }

  bool canManageSessionRole({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    return canModerateUser(
      roomId: roomId,
      actorId: actorId,
      targetUserId: targetUserId,
    );
  }

  // ---------------------------------------------------------------------------
  // CALL MOD — SESSION ONLY
  // ---------------------------------------------------------------------------

  bool assignCallMod({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    final targetKey = _key(roomId, targetUserId);

    // Never override permanent Admin/Owner authority.
    if (_permanentAuthorities.containsKey(targetKey)) {
      return false;
    }

    _sessionAuthorities[targetKey] = CircleAuthority.callMod;
    return true;
  }

  bool removeCallMod({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    _sessionAuthorities.remove(_key(roomId, targetUserId));
    return true;
  }

  /// MUST be called when a live session ends/restarts.
  ///
  /// Call Mods are intentionally never persisted.
  void clearSessionRoles(String roomId) {
    _sessionAuthorities.removeWhere((key, _) => key.startsWith('$roomId::'));
  }

  // ---------------------------------------------------------------------------
  // MODERATION STATUS
  // ---------------------------------------------------------------------------

  CircleModerationProfile moderationProfile({
    required String roomId,
    required String userId,
  }) {
    return _moderation[_key(roomId, userId)] ??
        CircleModerationProfile(roomId: roomId, userId: userId);
  }

  bool isBanned({required String roomId, required String userId}) {
    return moderationProfile(roomId: roomId, userId: userId).isBanned;
  }

  bool isRevoked({required String roomId, required String userId}) {
    return moderationProfile(roomId: roomId, userId: userId).isRevoked;
  }

  bool canEnter({required String roomId, required String userId}) {
    return !isBanned(roomId: roomId, userId: userId);
  }

  bool canFreelySpeak({required String roomId, required String userId}) {
    final profile = moderationProfile(roomId: roomId, userId: userId);

    return !profile.isBanned && !profile.isRevoked;
  }

  bool canBeExplicitlyInvitedToPanel({
    required String roomId,
    required String userId,
  }) {
    return !isBanned(roomId: roomId, userId: userId);
  }

  String _recordId() => 'moderation_${DateTime.now().microsecondsSinceEpoch}';

  CircleModerationRecord _createRecord({
    required String roomId,
    required String userId,
    required String userName,
    required CircleModerationActionType action,
    required String reason,
    required String actorId,
    required String actorName,
    required CircleAuthority actorAuthority,
    List<String> relevantMessageIds = const [],
  }) {
    final record = CircleModerationRecord(
      id: _recordId(),
      roomId: roomId,
      userId: userId,
      userName: userName,
      action: action,
      reason: reason,
      performedById: actorId,
      performedByName: actorName,
      performedByAuthority: actorAuthority,
      createdAt: DateTime.now(),
      relevantMessageIds: relevantMessageIds,
    );

    _records.add(record);
    cleanupExpiredLogs();

    return record;
  }

  bool revoke({
    required String roomId,
    required String targetUserId,
    required String targetUserName,
    required String actorId,
    required String actorName,
    required String reason,
    List<String> relevantMessageIds = const [],
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    if (targetUserId == actorId) return false;

    final current = moderationProfile(roomId: roomId, userId: targetUserId);

    if (current.isBanned) return false;

    _moderation[_key(roomId, targetUserId)] = current.copyWith(
      status: CircleModerationStatus.revoked,
      revokedAt: DateTime.now(),
      reason: reason.trim(),
      moderatedById: actorId,
      moderatedByName: actorName,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: CircleModerationActionType.revoke,
      reason: reason.trim(),
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
      relevantMessageIds: relevantMessageIds,
    );

    return true;
  }

  bool unrevoke({
    required String roomId,
    required String targetUserId,
    required String targetUserName,
    required String actorId,
    required String actorName,
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    final current = moderationProfile(roomId: roomId, userId: targetUserId);

    if (!current.isRevoked) return false;

    _moderation[_key(roomId, targetUserId)] = current.copyWith(
      status: CircleModerationStatus.normal,
      clearRevokedAt: true,
      clearReason: true,
      clearModerator: true,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: CircleModerationActionType.unrevoke,
      reason: 'Participation restriction removed.',
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
    );

    return true;
  }

  CircleModerationRecord? ban({
    required String roomId,
    required String targetUserId,
    required String targetUserName,
    required String actorId,
    required String actorName,
    required String reason,
    List<String> relevantMessageIds = const [],
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return null;
    }

    if (targetUserId == actorId) return null;

    final current = moderationProfile(roomId: roomId, userId: targetUserId);

    _moderation[_key(roomId, targetUserId)] = current.copyWith(
      status: CircleModerationStatus.banned,
      bannedAt: DateTime.now(),
      reason: reason.trim(),
      moderatedById: actorId,
      moderatedByName: actorName,
    );

    final record = _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: CircleModerationActionType.ban,
      reason: reason.trim(),
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
      relevantMessageIds: relevantMessageIds,
    );

    _banNotifications.putIfAbsent(targetUserId, () => []).add(record);

    return record;
  }

  bool unban({
    required String roomId,
    required String targetUserId,
    required String targetUserName,
    required String actorId,
    required String actorName,
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    final current = moderationProfile(roomId: roomId, userId: targetUserId);

    if (!current.isBanned) return false;

    _moderation[_key(roomId, targetUserId)] = current.copyWith(
      status: CircleModerationStatus.normal,
      clearBannedAt: true,
      clearReason: true,
      clearModerator: true,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: CircleModerationActionType.unban,
      reason: 'Circle ban removed.',
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
    );

    return true;
  }

  List<CircleModerationProfile> revokedUsers(String roomId) {
    return _moderation.values
        .where((profile) => profile.roomId == roomId && profile.isRevoked)
        .toList();
  }

  List<CircleModerationProfile> bannedUsers(String roomId) {
    return _moderation.values
        .where((profile) => profile.roomId == roomId && profile.isBanned)
        .toList();
  }

  // ---------------------------------------------------------------------------
  // MODERATION LOGS
  // ---------------------------------------------------------------------------

  List<CircleModerationRecord> moderationLogs({
    required String roomId,
    String? userId,
  }) {
    cleanupExpiredLogs();

    return _records
        .where(
          (record) =>
              record.roomId == roomId &&
              (userId == null || record.userId == userId),
        )
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void cleanupExpiredLogs() {
    _records.removeWhere((record) => record.isExpired);
  }

  bool deleteModerationLog({
    required String roomId,
    required String actorId,
    required String recordId,
  }) {
    if (!isOwner(roomId: roomId, userId: actorId)) {
      return false;
    }

    _records.removeWhere(
      (record) => record.id == recordId && record.roomId == roomId,
    );

    return true;
  }

  // ---------------------------------------------------------------------------
  // BAN NOTIFICATION FOUNDATION
  // ---------------------------------------------------------------------------

  List<CircleModerationRecord> banNotificationsFor(String userId) {
    return List.unmodifiable(_banNotifications[userId] ?? const []);
  }

  // ---------------------------------------------------------------------------
  // BAN APPEALS
  // ---------------------------------------------------------------------------

  String _appealId() => 'appeal_${DateTime.now().microsecondsSinceEpoch}';

  CircleBanAppeal? submitAppeal({
    required String roomId,
    required String roomName,
    required String userId,
    required String userName,
    required String explanation,
  }) {
    final text = explanation.trim();

    if (text.isEmpty) return null;

    final ban = moderationLogs(roomId: roomId, userId: userId)
        .where((record) => record.action == CircleModerationActionType.ban)
        .toList();

    if (ban.isEmpty) return null;

    final existingPending = _appeals.any(
      (appeal) =>
          appeal.roomId == roomId &&
          appeal.userId == userId &&
          appeal.status == CircleAppealStatus.pending,
    );

    if (existingPending) return null;

    final appeal = CircleBanAppeal(
      id: _appealId(),
      roomId: roomId,
      roomName: roomName,
      userId: userId,
      userName: userName,
      banRecordId: ban.first.id,
      explanation: text,
      submittedAt: DateTime.now(),
    );

    _appeals.add(appeal);

    return appeal;
  }

  List<CircleBanAppeal> appeals({required String roomId}) {
    return _appeals.where((appeal) => appeal.roomId == roomId).toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
  }

  bool reviewAppeal({
    required String roomId,
    required String appealId,
    required String actorId,
    required String actorName,
    required CircleAppealStatus status,
    String reviewNote = '',
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    if (status == CircleAppealStatus.pending) {
      return false;
    }

    final index = _appeals.indexWhere(
      (appeal) => appeal.id == appealId && appeal.roomId == roomId,
    );

    if (index == -1) return false;

    final appeal = _appeals[index];

    _appeals[index] = appeal.copyWith(
      status: status,
      reviewedAt: DateTime.now(),
      reviewedById: actorId,
      reviewedByName: actorName,
      reviewNote: reviewNote.trim(),
    );

    return true;
  }

  // ---------------------------------------------------------------------------
  // CIRCLE STORY PRIVACY
  // ---------------------------------------------------------------------------

  CircleStoryPrivacy storyPrivacy({
    required String roomId,
    required String userId,
  }) {
    return _storyPrivacy[_key(roomId, userId)] ?? const CircleStoryPrivacy();
  }

  void updateStoryPrivacy({
    required String roomId,
    required String userId,
    bool? relationship,
    bool? contribution,
  }) {
    final key = _key(roomId, userId);
    final current = storyPrivacy(roomId: roomId, userId: userId);

    _storyPrivacy[key] = current.copyWith(
      showRelationshipMilestones: relationship,
      showContributionMilestones: contribution,
    );
  }

  bool canViewStoryGroup({
    required String roomId,
    required String targetUserId,
    required CircleStoryPrivacyGroup group,
  }) {
    return storyPrivacy(roomId: roomId, userId: targetUserId).visible(group);
  }
}
