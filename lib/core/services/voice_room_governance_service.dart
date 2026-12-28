import '../models/voice_room_governance.dart';
import '../models/voice_room_moderation.dart'
    show
        VoiceRoomModerationStatus,
        VoiceRoomModerationActionType,
        VoiceRoomAppealStatus;

class VoiceRoomGovernanceService {
  VoiceRoomGovernanceService._();

  static final VoiceRoomGovernanceService instance =
      VoiceRoomGovernanceService._();

  final Map<String, VoiceRoomModerationProfile> _moderation = {};
  final List<VoiceRoomGovernanceRecord> _records = [];
  final List<VoiceRoomBanAppeal> _appeals = [];

  final Map<String, VoiceRoomAuthority> _permanentAuthorities = {};
  final Map<String, VoiceRoomAuthority> _sessionAuthorities = {};

  final Map<String, VoiceRoomStoryPrivacy> _storyPrivacy = {};

  final Map<String, List<VoiceRoomGovernanceRecord>> _banNotifications = {};

  String _key(String roomId, String userId) => '$roomId::$userId';

  VoiceRoomAuthority authority({
    required String roomId,
    required String userId,
  }) {
    final key = _key(roomId, userId);

    return _permanentAuthorities[key] ??
        _sessionAuthorities[key] ??
        VoiceRoomAuthority.normal;
  }

  void setPermanentAuthority({
    required String roomId,
    required String userId,
    required VoiceRoomAuthority authority,
  }) {
    final key = _key(roomId, userId);

    if (authority == VoiceRoomAuthority.owner ||
        authority == VoiceRoomAuthority.admin) {
      _permanentAuthorities[key] = authority;
      _sessionAuthorities.remove(key);
    }
  }

  /// Rebuilds permanent authority from the current room record.
  /// Call Mods remain session-only.
  void syncPermanentAuthorities({
    required String roomId,
    required String ownerId,
    required Iterable<String> adminIds,
  }) {
    final prefix = '$roomId::';
    _permanentAuthorities.removeWhere((key, _) => key.startsWith(prefix));

    final ownerKey = _key(roomId, ownerId);
    _permanentAuthorities[ownerKey] = VoiceRoomAuthority.owner;
    _sessionAuthorities.remove(ownerKey);

    for (final userId in adminIds) {
      if (userId.isEmpty || userId == ownerId) continue;
      final key = _key(roomId, userId);
      _permanentAuthorities[key] = VoiceRoomAuthority.admin;
      _sessionAuthorities.remove(key);
    }
  }

  bool canManagePermanentModeration({
    required String roomId,
    required String userId,
  }) {
    final role = authority(roomId: roomId, userId: userId);

    return role == VoiceRoomAuthority.owner || role == VoiceRoomAuthority.admin;
  }

  bool isOwner({required String roomId, required String userId}) {
    return authority(roomId: roomId, userId: userId) ==
        VoiceRoomAuthority.owner;
  }

  bool canSessionModerate({required String roomId, required String userId}) {
    final role = authority(roomId: roomId, userId: userId);

    return role == VoiceRoomAuthority.owner ||
        role == VoiceRoomAuthority.admin ||
        role == VoiceRoomAuthority.callMod;
  }

  int authorityRank(VoiceRoomAuthority authority) {
    switch (authority) {
      case VoiceRoomAuthority.normal:
        return 0;
      case VoiceRoomAuthority.callMod:
        return 1;
      case VoiceRoomAuthority.admin:
        return 2;
      case VoiceRoomAuthority.owner:
        return 3;
    }
  }

  bool outranks({
    required VoiceRoomAuthority actor,
    required VoiceRoomAuthority target,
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
    if (roomId.trim().isEmpty ||
        actorId.trim().isEmpty ||
        targetUserId.trim().isEmpty ||
        actorId == targetUserId) {
      return false;
    }

    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    final targetKey = _key(roomId, targetUserId);

    // Never override permanent Admin/Owner authority.
    if (_permanentAuthorities.containsKey(targetKey)) {
      return false;
    }

    _sessionAuthorities[targetKey] = VoiceRoomAuthority.callMod;
    return true;
  }

  bool removeCallMod({
    required String roomId,
    required String actorId,
    required String targetUserId,
  }) {
    if (roomId.trim().isEmpty ||
        actorId.trim().isEmpty ||
        targetUserId.trim().isEmpty ||
        actorId == targetUserId) {
      return false;
    }

    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    final targetKey = _key(roomId, targetUserId);
    if (_sessionAuthorities[targetKey] != VoiceRoomAuthority.callMod) {
      return false;
    }

    _sessionAuthorities.remove(targetKey);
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

  VoiceRoomModerationProfile moderationProfile({
    required String roomId,
    required String userId,
  }) {
    return _moderation[_key(roomId, userId)] ??
        VoiceRoomModerationProfile(roomId: roomId, userId: userId);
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

  VoiceRoomGovernanceRecord _createRecord({
    required String roomId,
    required String userId,
    required String userName,
    required VoiceRoomModerationActionType action,
    required String reason,
    required String actorId,
    required String actorName,
    required VoiceRoomAuthority actorAuthority,
    List<String> relevantMessageIds = const [],
  }) {
    final record = VoiceRoomGovernanceRecord(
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
      status: VoiceRoomModerationStatus.revoked,
      revokedAt: DateTime.now(),
      reason: reason.trim(),
      moderatedById: actorId,
      moderatedByName: actorName,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: VoiceRoomModerationActionType.revoke,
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
      status: VoiceRoomModerationStatus.normal,
      clearRevokedAt: true,
      clearReason: true,
      clearModerator: true,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: VoiceRoomModerationActionType.unrevoke,
      reason: 'Participation restriction removed.',
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
    );

    return true;
  }

  VoiceRoomGovernanceRecord? ban({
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
      status: VoiceRoomModerationStatus.banned,
      bannedAt: DateTime.now(),
      reason: reason.trim(),
      moderatedById: actorId,
      moderatedByName: actorName,
    );

    final record = _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: VoiceRoomModerationActionType.ban,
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
      status: VoiceRoomModerationStatus.normal,
      clearBannedAt: true,
      clearReason: true,
      clearModerator: true,
    );

    _createRecord(
      roomId: roomId,
      userId: targetUserId,
      userName: targetUserName,
      action: VoiceRoomModerationActionType.unban,
      reason: 'Voice Room ban removed.',
      actorId: actorId,
      actorName: actorName,
      actorAuthority: authority(roomId: roomId, userId: actorId),
    );

    return true;
  }

  List<VoiceRoomModerationProfile> revokedUsers(String roomId) {
    return _moderation.values
        .where((profile) => profile.roomId == roomId && profile.isRevoked)
        .toList();
  }

  List<VoiceRoomModerationProfile> bannedUsers(String roomId) {
    return _moderation.values
        .where((profile) => profile.roomId == roomId && profile.isBanned)
        .toList();
  }

  // ---------------------------------------------------------------------------
  // MODERATION LOGS
  // ---------------------------------------------------------------------------

  List<VoiceRoomGovernanceRecord> moderationLogs({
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

  List<VoiceRoomGovernanceRecord> banNotificationsFor(String userId) {
    return List.unmodifiable(_banNotifications[userId] ?? const []);
  }

  // ---------------------------------------------------------------------------
  // BAN APPEALS
  // ---------------------------------------------------------------------------

  String _appealId() => 'appeal_${DateTime.now().microsecondsSinceEpoch}';

  VoiceRoomBanAppeal? submitAppeal({
    required String roomId,
    required String roomName,
    required String userId,
    required String userName,
    required String explanation,
  }) {
    final text = explanation.trim();

    if (text.isEmpty) return null;

    final ban = moderationLogs(roomId: roomId, userId: userId)
        .where((record) => record.action == VoiceRoomModerationActionType.ban)
        .toList();

    if (ban.isEmpty) return null;

    final existingPending = _appeals.any(
      (appeal) =>
          appeal.roomId == roomId &&
          appeal.userId == userId &&
          appeal.status == VoiceRoomAppealStatus.pending,
    );

    if (existingPending) return null;

    final appeal = VoiceRoomBanAppeal(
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

  List<VoiceRoomBanAppeal> appeals({required String roomId}) {
    return _appeals.where((appeal) => appeal.roomId == roomId).toList()
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
  }

  bool reviewAppeal({
    required String roomId,
    required String appealId,
    required String actorId,
    required String actorName,
    required VoiceRoomAppealStatus status,
    String reviewNote = '',
  }) {
    if (!canManagePermanentModeration(roomId: roomId, userId: actorId)) {
      return false;
    }

    if (status == VoiceRoomAppealStatus.pending) {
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

  VoiceRoomStoryPrivacy storyPrivacy({
    required String roomId,
    required String userId,
  }) {
    return _storyPrivacy[_key(roomId, userId)] ?? const VoiceRoomStoryPrivacy();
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
    required VoiceRoomGovernancePrivacyGroup group,
  }) {
    return storyPrivacy(roomId: roomId, userId: targetUserId).visible(group);
  }
}
