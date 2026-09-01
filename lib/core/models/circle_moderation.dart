enum CircleModerationStatus { normal, revoked, banned }

enum CircleModerationActionType { revoke, unrevoke, ban, unban }

enum CircleAppealStatus { pending, reviewed, accepted, rejected }

class CircleModerationRecord {
  final String id;
  final String roomId;
  final String userId;
  final CircleModerationStatus status;
  final String? reason;
  final String moderatorId;
  final String moderatorName;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Map<String, dynamic> data;

  const CircleModerationRecord({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.status,
    this.reason,
    required this.moderatorId,
    required this.moderatorName,
    required this.createdAt,
    required this.updatedAt,
    this.data = const {},
  });

  CircleModerationRecord copyWith({
    CircleModerationStatus? status,
    String? reason,
    String? moderatorId,
    String? moderatorName,
    DateTime? updatedAt,
    Map<String, dynamic>? data,
  }) {
    return CircleModerationRecord(
      id: id,
      roomId: roomId,
      userId: userId,
      status: status ?? this.status,
      reason: reason ?? this.reason,
      moderatorId: moderatorId ?? this.moderatorId,
      moderatorName: moderatorName ?? this.moderatorName,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      data: data ?? this.data,
    );
  }

  bool get isNormal => status == CircleModerationStatus.normal;
  bool get isRevoked => status == CircleModerationStatus.revoked;
  bool get isBanned => status == CircleModerationStatus.banned;

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'roomId': roomId,
      'userId': userId,
      'status': status.name,
      'reason': reason,
      'moderatorId': moderatorId,
      'moderatorName': moderatorName,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'data': data,
    };
  }

  factory CircleModerationRecord.fromMap(String id, Map<Object?, Object?> map) {
    final rawStatus = map['status']?.toString();

    final status = CircleModerationStatus.values.firstWhere(
      (item) => item.name == rawStatus,
      orElse: () => CircleModerationStatus.normal,
    );

    final rawData = map['data'];

    final data = rawData is Map
        ? Map<String, dynamic>.from(
            rawData.map((key, value) => MapEntry(key.toString(), value)),
          )
        : <String, dynamic>{};

    return CircleModerationRecord(
      id: id,
      roomId: map['roomId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      status: status,
      reason: map['reason']?.toString(),
      moderatorId: map['moderatorId']?.toString() ?? '',
      moderatorName: map['moderatorName']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['createdAt']?.toString() ?? '') ?? 0,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['updatedAt']?.toString() ?? '') ?? 0,
      ),
      data: data,
    );
  }
}

class CircleAppeal {
  final String id;
  final String roomId;
  final String userId;
  final String moderationRecordId;
  final String text;
  final CircleAppealStatus status;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final String? reviewerId;
  final String? reviewerName;
  final String? reviewNote;

  const CircleAppeal({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.moderationRecordId,
    required this.text,
    this.status = CircleAppealStatus.pending,
    required this.submittedAt,
    this.reviewedAt,
    this.reviewerId,
    this.reviewerName,
    this.reviewNote,
  });

  CircleAppeal copyWith({
    CircleAppealStatus? status,
    DateTime? reviewedAt,
    String? reviewerId,
    String? reviewerName,
    String? reviewNote,
  }) {
    return CircleAppeal(
      id: id,
      roomId: roomId,
      userId: userId,
      moderationRecordId: moderationRecordId,
      text: text,
      status: status ?? this.status,
      submittedAt: submittedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewerId: reviewerId ?? this.reviewerId,
      reviewerName: reviewerName ?? this.reviewerName,
      reviewNote: reviewNote ?? this.reviewNote,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'roomId': roomId,
      'userId': userId,
      'moderationRecordId': moderationRecordId,
      'text': text,
      'status': status.name,
      'submittedAt': submittedAt.millisecondsSinceEpoch,
      'reviewedAt': reviewedAt?.millisecondsSinceEpoch,
      'reviewerId': reviewerId,
      'reviewerName': reviewerName,
      'reviewNote': reviewNote,
    };
  }

  factory CircleAppeal.fromMap(String id, Map<Object?, Object?> map) {
    final rawStatus = map['status']?.toString();

    final status = CircleAppealStatus.values.firstWhere(
      (item) => item.name == rawStatus,
      orElse: () => CircleAppealStatus.pending,
    );

    final reviewedMillis = int.tryParse(map['reviewedAt']?.toString() ?? '');

    return CircleAppeal(
      id: id,
      roomId: map['roomId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      moderationRecordId: map['moderationRecordId']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      status: status,
      submittedAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['submittedAt']?.toString() ?? '') ?? 0,
      ),
      reviewedAt: reviewedMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(reviewedMillis),
      reviewerId: map['reviewerId']?.toString(),
      reviewerName: map['reviewerName']?.toString(),
      reviewNote: map['reviewNote']?.toString(),
    );
  }
}

class CircleModerationLog {
  final String id;
  final String roomId;
  final String targetUserId;
  final CircleModerationActionType action;
  final String? reason;
  final String moderatorId;
  final String moderatorName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final List<String> contextMessageIds;

  const CircleModerationLog({
    required this.id,
    required this.roomId,
    required this.targetUserId,
    required this.action,
    this.reason,
    required this.moderatorId,
    required this.moderatorName,
    required this.createdAt,
    required this.expiresAt,
    this.contextMessageIds = const [],
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'roomId': roomId,
      'targetUserId': targetUserId,
      'action': action.name,
      'reason': reason,
      'moderatorId': moderatorId,
      'moderatorName': moderatorName,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'expiresAt': expiresAt.millisecondsSinceEpoch,
      'contextMessageIds': contextMessageIds,
    };
  }

  factory CircleModerationLog.fromMap(String id, Map<Object?, Object?> map) {
    final rawAction = map['action']?.toString();

    final action = CircleModerationActionType.values.firstWhere(
      (item) => item.name == rawAction,
      orElse: () => CircleModerationActionType.revoke,
    );

    final rawContext = map['contextMessageIds'];

    final contextMessageIds = rawContext is List
        ? rawContext.map((item) => item.toString()).toList()
        : <String>[];

    return CircleModerationLog(
      id: id,
      roomId: map['roomId']?.toString() ?? '',
      targetUserId: map['targetUserId']?.toString() ?? '',
      action: action,
      reason: map['reason']?.toString(),
      moderatorId: map['moderatorId']?.toString() ?? '',
      moderatorName: map['moderatorName']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['createdAt']?.toString() ?? '') ?? 0,
      ),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['expiresAt']?.toString() ?? '') ?? 0,
      ),
      contextMessageIds: contextMessageIds,
    );
  }
}
