enum CircleMembershipRequestStatus { pending, approved, rejected }

class CircleMembershipRequest {
  final String id;
  final String roomId;
  final String userId;
  final String userName;
  final DateTime createdAt;
  final CircleMembershipRequestStatus status;
  final DateTime? reviewedAt;
  final String? reviewedById;

  const CircleMembershipRequest({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.userName,
    required this.createdAt,
    this.status = CircleMembershipRequestStatus.pending,
    this.reviewedAt,
    this.reviewedById,
  });

  bool get isPending => status == CircleMembershipRequestStatus.pending;

  CircleMembershipRequest copyWith({
    CircleMembershipRequestStatus? status,
    DateTime? reviewedAt,
    String? reviewedById,
  }) {
    return CircleMembershipRequest(
      id: id,
      roomId: roomId,
      userId: userId,
      userName: userName,
      createdAt: createdAt,
      status: status ?? this.status,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewedById: reviewedById ?? this.reviewedById,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'roomId': roomId,
      'userId': userId,
      'userName': userName,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'status': status.name,
      'reviewedAt': reviewedAt?.millisecondsSinceEpoch,
      'reviewedById': reviewedById,
    };
  }

  factory CircleMembershipRequest.fromMap(Map<dynamic, dynamic> map) {
    DateTime readDate(dynamic value, DateTime fallback) {
      if (value is int) {
        return DateTime.fromMillisecondsSinceEpoch(value);
      }

      if (value is num) {
        return DateTime.fromMillisecondsSinceEpoch(value.toInt());
      }

      return fallback;
    }

    final now = DateTime.now();

    final statusName = map['status']?.toString() ?? 'pending';

    final status = CircleMembershipRequestStatus.values.firstWhere(
      (item) => item.name == statusName,
      orElse: () => CircleMembershipRequestStatus.pending,
    );

    final rawReviewedAt = map['reviewedAt'];

    DateTime? reviewedAt;

    if (rawReviewedAt is int) {
      reviewedAt = DateTime.fromMillisecondsSinceEpoch(rawReviewedAt);
    } else if (rawReviewedAt is num) {
      reviewedAt = DateTime.fromMillisecondsSinceEpoch(rawReviewedAt.toInt());
    }

    return CircleMembershipRequest(
      id: map['id']?.toString() ?? '',
      roomId: map['roomId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      userName: map['userName']?.toString() ?? '',
      createdAt: readDate(map['createdAt'], now),
      status: status,
      reviewedAt: reviewedAt,
      reviewedById: map['reviewedById']?.toString(),
    );
  }
}
