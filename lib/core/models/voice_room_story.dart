enum VoiceRoomStoryMilestoneType {
  firstDiscovered,
  placeClaimed,
  memberAnniversary,
  firstHosted,
  becameCircleTeam,
}

enum VoiceRoomStoryPrivacyGroup { relationship, contribution }

class VoiceRoomStoryMilestone {
  final String id;
  final String circleId;
  final String userId;
  final VoiceRoomStoryMilestoneType type;
  final DateTime createdAt;

  const VoiceRoomStoryMilestone({
    required this.id,
    required this.circleId,
    required this.userId,
    required this.type,
    required this.createdAt,
  });

  VoiceRoomStoryPrivacyGroup get privacyGroup {
    switch (type) {
      case VoiceRoomStoryMilestoneType.firstDiscovered:
      case VoiceRoomStoryMilestoneType.placeClaimed:
      case VoiceRoomStoryMilestoneType.memberAnniversary:
        return VoiceRoomStoryPrivacyGroup.relationship;

      case VoiceRoomStoryMilestoneType.firstHosted:
      case VoiceRoomStoryMilestoneType.becameCircleTeam:
        return VoiceRoomStoryPrivacyGroup.contribution;
    }
  }

  String get emoji {
    switch (type) {
      case VoiceRoomStoryMilestoneType.firstDiscovered:
        return '🫧';
      case VoiceRoomStoryMilestoneType.placeClaimed:
        return '❤️';
      case VoiceRoomStoryMilestoneType.memberAnniversary:
        return '🎉';
      case VoiceRoomStoryMilestoneType.firstHosted:
        return '🎙️';
      case VoiceRoomStoryMilestoneType.becameCircleTeam:
        return '🛡️';
    }
  }

  String get title {
    switch (type) {
      case VoiceRoomStoryMilestoneType.firstDiscovered:
        return 'First discovered';
      case VoiceRoomStoryMilestoneType.placeClaimed:
        return 'Place claimed';
      case VoiceRoomStoryMilestoneType.memberAnniversary:
        return 'One year here';
      case VoiceRoomStoryMilestoneType.firstHosted:
        return 'First hosted';
      case VoiceRoomStoryMilestoneType.becameCircleTeam:
        return 'Became Voice Room Team';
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

  factory VoiceRoomStoryMilestone.fromMap(Map<dynamic, dynamic> map) {
    final typeName = map['type']?.toString() ?? '';
    final type = VoiceRoomStoryMilestoneType.values.firstWhere(
      (item) => item.name == typeName,
      orElse: () => VoiceRoomStoryMilestoneType.firstDiscovered,
    );

    final rawCreatedAt = map['createdAt'];
    final createdAtMillis = rawCreatedAt is int
        ? rawCreatedAt
        : int.tryParse(rawCreatedAt?.toString() ?? '') ?? 0;

    return VoiceRoomStoryMilestone(
      id: map['id']?.toString() ?? '',
      circleId: map['circleId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      type: type,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMillis),
    );
  }
}
