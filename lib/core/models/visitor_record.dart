class VisitorRecord {
  final String profileUserId;
  final String visitorUserId;
  final DateTime visitedAt;
  final bool anonymous;

  const VisitorRecord({
    required this.profileUserId,
    required this.visitorUserId,
    required this.visitedAt,
    this.anonymous = false,
  });

  VisitorRecord copyWith({
    String? profileUserId,
    String? visitorUserId,
    DateTime? visitedAt,
    bool? anonymous,
  }) {
    return VisitorRecord(
      profileUserId: profileUserId ?? this.profileUserId,
      visitorUserId: visitorUserId ?? this.visitorUserId,
      visitedAt: visitedAt ?? this.visitedAt,
      anonymous: anonymous ?? this.anonymous,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'profileUserId': profileUserId,
      'visitorUserId': visitorUserId,
      'visitedAt': visitedAt.millisecondsSinceEpoch,
      'anonymous': anonymous,
    };
  }

  factory VisitorRecord.fromMap(
    String visitorUserId,
    Map<Object?, Object?> map,
  ) {
    return VisitorRecord(
      profileUserId: map['profileUserId']?.toString() ?? '',
      visitorUserId: visitorUserId,
      visitedAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['visitedAt']?.toString() ?? '') ?? 0,
      ),
      anonymous: map['anonymous'] == true,
    );
  }
}
