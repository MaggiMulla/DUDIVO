enum CircleModerationStatus { normal, revoked, banned }

enum CircleAppealStatus { pending, reviewed, accepted, rejected }

enum CircleStoryPrivacyGroup { relationship, contribution }

enum CircleModerationActionType { revoke, unrevoke, ban, unban }

enum CircleAuthority { normal, callMod, admin, owner }

class CircleModerationRecord {
  final String id;
  final String roomId;
  final String userId;
  final String userName;

  final CircleModerationActionType action;
  final String reason;

  final String performedById;
  final String performedByName;
  final CircleAuthority performedByAuthority;

  final DateTime createdAt;
  final List<String> relevantMessageIds;

  const CircleModerationRecord({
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

class CircleModerationProfile {
  final String roomId;
  final String userId;

  final CircleModerationStatus status;

  final DateTime? revokedAt;
  final DateTime? bannedAt;

  final String? reason;
  final String? moderatedById;
  final String? moderatedByName;

  const CircleModerationProfile({
    required this.roomId,
    required this.userId,
    this.status = CircleModerationStatus.normal,
    this.revokedAt,
    this.bannedAt,
    this.reason,
    this.moderatedById,
    this.moderatedByName,
  });

  bool get isNormal => status == CircleModerationStatus.normal;
  bool get isRevoked => status == CircleModerationStatus.revoked;
  bool get isBanned => status == CircleModerationStatus.banned;

  CircleModerationProfile copyWith({
    CircleModerationStatus? status,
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
    return CircleModerationProfile(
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

class CircleBanAppeal {
  final String id;
  final String roomId;
  final String roomName;

  final String userId;
  final String userName;

  final String banRecordId;
  final String explanation;

  final DateTime submittedAt;

  final CircleAppealStatus status;

  final DateTime? reviewedAt;
  final String? reviewedById;
  final String? reviewedByName;
  final String? reviewNote;

  const CircleBanAppeal({
    required this.id,
    required this.roomId,
    required this.roomName,
    required this.userId,
    required this.userName,
    required this.banRecordId,
    required this.explanation,
    required this.submittedAt,
    this.status = CircleAppealStatus.pending,
    this.reviewedAt,
    this.reviewedById,
    this.reviewedByName,
    this.reviewNote,
  });

  CircleBanAppeal copyWith({
    CircleAppealStatus? status,
    DateTime? reviewedAt,
    String? reviewedById,
    String? reviewedByName,
    String? reviewNote,
  }) {
    return CircleBanAppeal(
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

class CircleStoryPrivacy {
  final bool showRelationshipMilestones;
  final bool showContributionMilestones;

  const CircleStoryPrivacy({
    this.showRelationshipMilestones = true,
    this.showContributionMilestones = true,
  });

  bool visible(CircleStoryPrivacyGroup group) {
    switch (group) {
      case CircleStoryPrivacyGroup.relationship:
        return showRelationshipMilestones;
      case CircleStoryPrivacyGroup.contribution:
        return showContributionMilestones;
    }
  }

  CircleStoryPrivacy copyWith({
    bool? showRelationshipMilestones,
    bool? showContributionMilestones,
  }) {
    return CircleStoryPrivacy(
      showRelationshipMilestones:
          showRelationshipMilestones ?? this.showRelationshipMilestones,
      showContributionMilestones:
          showContributionMilestones ?? this.showContributionMilestones,
    );
  }
}

class CircleSessionRole {
  final String roomId;
  final String userId;
  final CircleAuthority authority;

  const CircleSessionRole({
    required this.roomId,
    required this.userId,
    required this.authority,
  });

  bool get isCallMod => authority == CircleAuthority.callMod;
}
