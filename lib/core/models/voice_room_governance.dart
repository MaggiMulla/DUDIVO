import 'voice_room_moderation.dart';

enum VoiceRoomGovernancePrivacyGroup { relationship, contribution }

enum VoiceRoomAuthority { normal, callMod, admin, owner }

class VoiceRoomGovernanceRecord {
  final String id;
  final String roomId;
  final String userId;
  final String userName;

  final VoiceRoomModerationActionType action;
  final String reason;

  final String performedById;
  final String performedByName;
  final VoiceRoomAuthority performedByAuthority;

  final DateTime createdAt;
  final List<String> relevantMessageIds;

  const VoiceRoomGovernanceRecord({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.userName,
    required this.action,
    required this.reason,
    required this.performedById,
    required this.performedByName,
    required this.performedByAuthority,
    required this.createdAt,
    this.relevantMessageIds = const [],
  });

  bool get isExpired => DateTime.now().difference(createdAt).inDays >= 30;
}

class VoiceRoomModerationProfile {
  final String roomId;
  final String userId;

  final VoiceRoomModerationStatus status;

  final DateTime? revokedAt;
  final DateTime? bannedAt;

  final String? reason;
  final String? moderatedById;
  final String? moderatedByName;

  const VoiceRoomModerationProfile({
    required this.roomId,
    required this.userId,
    this.status = VoiceRoomModerationStatus.normal,
    this.revokedAt,
    this.bannedAt,
    this.reason,
    this.moderatedById,
    this.moderatedByName,
  });

  bool get isNormal => status == VoiceRoomModerationStatus.normal;
  bool get isRevoked => status == VoiceRoomModerationStatus.revoked;
  bool get isBanned => status == VoiceRoomModerationStatus.banned;

  VoiceRoomModerationProfile copyWith({
    VoiceRoomModerationStatus? status,
    DateTime? revokedAt,
    DateTime? bannedAt,
    String? reason,
    String? moderatedById,
    String? moderatedByName,
    bool clearRevokedAt = false,
    bool clearBannedAt = false,
    bool clearReason = false,
    bool clearModerator = false,
  }) {
    return VoiceRoomModerationProfile(
      roomId: roomId,
      userId: userId,
      status: status ?? this.status,
      revokedAt: clearRevokedAt ? null : (revokedAt ?? this.revokedAt),
      bannedAt: clearBannedAt ? null : (bannedAt ?? this.bannedAt),
      reason: clearReason ? null : (reason ?? this.reason),
      moderatedById: clearModerator
          ? null
          : (moderatedById ?? this.moderatedById),
      moderatedByName: clearModerator
          ? null
          : (moderatedByName ?? this.moderatedByName),
    );
  }
}

class VoiceRoomBanAppeal {
  final String id;
  final String roomId;
  final String roomName;

  final String userId;
  final String userName;

  final String banRecordId;
  final String explanation;

  final DateTime submittedAt;

  final VoiceRoomAppealStatus status;

  final DateTime? reviewedAt;
  final String? reviewedById;
  final String? reviewedByName;
  final String? reviewNote;

  const VoiceRoomBanAppeal({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.userId,
    required this.userName,
    required this.banRecordId,
    required this.explanation,
    required this.submittedAt,
    this.status = VoiceRoomAppealStatus.pending,
    this.reviewedAt,
    this.reviewedById,
    this.reviewedByName,
    this.reviewNote,
  });

  VoiceRoomBanAppeal copyWith({
    VoiceRoomAppealStatus? status,
    DateTime? reviewedAt,
    String? reviewedById,
    String? reviewedByName,
    String? reviewNote,
  }) {
    return VoiceRoomBanAppeal(
      id: id,
      roomId: roomId,
      roomName: roomName,
      userId: userId,
      userName: userName,
      banRecordId: banRecordId,
      explanation: explanation,
      submittedAt: submittedAt,
      status: status ?? this.status,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewedById: reviewedById ?? this.reviewedById,
      reviewedByName: reviewedByName ?? this.reviewedByName,
      reviewNote: reviewNote ?? this.reviewNote,
    );
  }
}

class VoiceRoomStoryPrivacy {
  final bool showRelationshipMilestones;
  final bool showContributionMilestones;

  const VoiceRoomStoryPrivacy({
    this.showRelationshipMilestones = true,
    this.showContributionMilestones = true,
  });

  bool visible(VoiceRoomGovernancePrivacyGroup group) {
    switch (group) {
      case VoiceRoomGovernancePrivacyGroup.relationship:
        return showRelationshipMilestones;
      case VoiceRoomGovernancePrivacyGroup.contribution:
        return showContributionMilestones;
    }
  }

  VoiceRoomStoryPrivacy copyWith({
    bool? showRelationshipMilestones,
    bool? showContributionMilestones,
  }) {
    return VoiceRoomStoryPrivacy(
      showRelationshipMilestones:
          showRelationshipMilestones ?? this.showRelationshipMilestones,
      showContributionMilestones:
          showContributionMilestones ?? this.showContributionMilestones,
    );
  }
}

class VoiceRoomSessionRole {
  final String roomId;
  final String userId;
  final VoiceRoomAuthority authority;

  const VoiceRoomSessionRole({
    required this.roomId,
    required this.userId,
    required this.authority,
  });

  bool get isCallMod => authority == VoiceRoomAuthority.callMod;
}
