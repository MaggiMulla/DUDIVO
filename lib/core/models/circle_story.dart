enum CircleStoryMilestoneType {
  firstDiscovered,
  placeClaimed,
  memberAnniversary,
  firstHosted,
  becameCircleTeam,
}

enum CircleStoryPrivacyGroup { relationship, contribution }

class CircleStoryMilestone {
  final String id;
  final String circleId;
  final String userId;
  final CircleStoryMilestoneType type;
  final DateTime createdAt;

  const CircleStoryMilestone({
    required this.id,
    required this.circleId,
    required this.userId,
    required this.type,
    required this.createdAt,
  });

  CircleStoryPrivacyGroup get privacyGroup {
    switch (type) {
      case CircleStoryMilestoneType.firstDiscovered:
      case CircleStoryMilestoneType.placeClaimed:
      case CircleStoryMilestoneType.memberAnniversary:
        return CircleStoryPrivacyGroup.relationship;

      case CircleStoryMilestoneType.firstHosted:
      case CircleStoryMilestoneType.becameCircleTeam:
        return CircleStoryPrivacyGroup.contribution;
    }
  }

  String get emoji {
    switch (type) {
      case CircleStoryMilestoneType.firstDiscovered:
        return '🫧';
      case CircleStoryMilestoneType.placeClaimed:
        return '❤️';
      case CircleStoryMilestoneType.memberAnniversary:
        return '🎉';
      case CircleStoryMilestoneType.firstHosted:
        return '🎙️';
      case CircleStoryMilestoneType.becameCircleTeam:
        return '🛡️';
    }
  }

  String get title {
    switch (type) {
      case CircleStoryMilestoneType.firstDiscovered:
        return 'First discovered';
      case CircleStoryMilestoneType.placeClaimed:
        return 'Place claimed';
      case CircleStoryMilestoneType.memberAnniversary:
        return 'One year here';
      case CircleStoryMilestoneType.firstHosted:
        return 'First hosted';
      case CircleStoryMilestoneType.becameCircleTeam:
        return 'Became Circle Team';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'circleId': circleId,
      'userId': userId,
      'type': type.name,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  factory CircleStoryMilestone.fromMap(Map<dynamic, dynamic> map) {
    final typeName = map['type']?.toString() ?? '';
    final type = CircleStoryMilestoneType.values.firstWhere(
      (item) => item.name == typeName,
      orElse: () => CircleStoryMilestoneType.firstDiscovered,
    );

    final rawCreatedAt = map['createdAt'];
    final createdAtMillis = rawCreatedAt is int
        ? rawCreatedAt
        : int.tryParse(rawCreatedAt?.toString() ?? '') ?? 0;

    return CircleStoryMilestone(
      id: map['id']?.toString() ?? '',
      circleId: map['circleId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      type: type,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMillis),
    );
  }
}
