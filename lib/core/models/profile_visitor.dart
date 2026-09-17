class ProfileVisitor {
  final String id;
  final String profileUserId;
  final String visitorUserId;
  final String visitorName;
  final DateTime visitedAt;

  const ProfileVisitor({
    required this.id,
    required this.profileUserId,
    required this.visitorUserId,
    required this.visitorName,
    required this.visitedAt,
  });

  ProfileVisitor copyWith({
    String? visitorName,
    DateTime? visitedAt,
  }) {
    return ProfileVisitor(
      id: id,
      profileUserId: profileUserId,
      visitorUserId: visitorUserId,
      visitorName: visitorName ?? this.visitorName,
      visitedAt: visitedAt ?? this.visitedAt,
    );
  }
}

enum VisitorVisibility {
  everyone,
  premiumOnly,
  hidden,
}
