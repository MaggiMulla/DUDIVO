enum VoiceRoomMembershipLevel { visitor, familiar, regular, member, circleTeam }

enum VoiceRoomMembershipMilestoneType {
  firstDiscovered,
  placeClaimed,
  memberAnniversary,
  firstHostedSession,
  becameCircleTeam,
}

class VoiceRoomMembershipMilestone {
  final VoiceRoomMembershipMilestoneType type;
  final DateTime happenedAt;

  /// Whether this milestone can be shown to other Voice Room users.
  ///
  /// Voice Room Team role visibility inside a Voice Room is controlled separately.
  /// This only controls historical Voice Room Story visibility.
  final bool visible;

  const VoiceRoomMembershipMilestone({
    required this.type,
    required this.happenedAt,
    this.visible = true,
  });

  String get title {
    switch (type) {
      case VoiceRoomMembershipMilestoneType.firstDiscovered:
        return 'First discovered';
      case VoiceRoomMembershipMilestoneType.placeClaimed:
        return 'Place claimed';
      case VoiceRoomMembershipMilestoneType.memberAnniversary:
        return 'Member anniversary';
      case VoiceRoomMembershipMilestoneType.firstHostedSession:
        return 'First hosted session';
      case VoiceRoomMembershipMilestoneType.becameCircleTeam:
        return 'Became Voice Room Team';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'happenedAt': happenedAt.millisecondsSinceEpoch,
      'visible': visible,
    };
  }

  factory VoiceRoomMembershipMilestone.fromMap(Map<String, dynamic> map) {
    final rawType = map['type'] as String?;
    final type = VoiceRoomMembershipMilestoneType.values.firstWhere(
      (item) => item.name == rawType,
      orElse: () => VoiceRoomMembershipMilestoneType.firstDiscovered,
    );

    final rawTime = map['happenedAt'];

    DateTime happenedAt;
    if (rawTime is int) {
      happenedAt = DateTime.fromMillisecondsSinceEpoch(rawTime);
    } else if (rawTime is num) {
      happenedAt = DateTime.fromMillisecondsSinceEpoch(rawTime.toInt());
    } else {
      happenedAt = DateTime.now();
    }

    return VoiceRoomMembershipMilestone(
      type: type,
      happenedAt: happenedAt,
      visible: map['visible'] as bool? ?? true,
    );
  }

  VoiceRoomMembershipMilestone copyWith({
    VoiceRoomMembershipMilestoneType? type,
    DateTime? happenedAt,
    bool? visible,
  }) {
    return VoiceRoomMembershipMilestone(
      type: type ?? this.type,
      happenedAt: happenedAt ?? this.happenedAt,
      visible: visible ?? this.visible,
    );
  }
}

class VoiceRoomMembership {
  final String roomId;
  final String userId;
  final String userName;

  final VoiceRoomMembershipLevel level;

  /// First meaningful discovery of this Voice Room.
  final DateTime connectedAt;

  final DateTime lastActiveAt;

  /// Internal relationship signals.
  ///
  /// These are intentionally NOT public engagement statistics.
  /// They exist only for Circle Gravity progression.
  final int visits;
  final int sessionsJoined;
  final int messagesSent;
  final int speakingSessions;

  /// Explicit membership consent moment.
  final DateTime? claimedAt;

  /// Owner-only override:
  ///
  /// If false, the user can still see their own claimed date and the
  /// Voice Room Owner can see it, but Admins/others cannot.
  final bool showClaimedDate;

  /// Voice Room Story history.
  final List<VoiceRoomMembershipMilestone> story;

  const VoiceRoomMembership({
    required this.roomId,
    required this.userId,
    required this.userName,
    this.level = VoiceRoomMembershipLevel.visitor,
    required this.connectedAt,
    required this.lastActiveAt,
    this.visits = 0,
    this.sessionsJoined = 0,
    this.messagesSent = 0,
    this.speakingSessions = 0,
    this.claimedAt,
    this.showClaimedDate = true,
    this.story = const [],
  });

  bool get isVisitor => level == VoiceRoomMembershipLevel.visitor;
  bool get isFamiliar => level == VoiceRoomMembershipLevel.familiar;
  bool get isRegular => level == VoiceRoomMembershipLevel.regular;
  bool get isMember => level == VoiceRoomMembershipLevel.member;
  bool get isVoiceRoomTeam => level == VoiceRoomMembershipLevel.circleTeam;

  bool get hasClaimedPlace => claimedAt != null;

  String get levelLabel {
    switch (level) {
      case VoiceRoomMembershipLevel.visitor:
        return 'Visitor';
      case VoiceRoomMembershipLevel.familiar:
        return 'Familiar';
      case VoiceRoomMembershipLevel.regular:
        return 'Regular';
      case VoiceRoomMembershipLevel.member:
        return 'Member';
      case VoiceRoomMembershipLevel.circleTeam:
        return 'Voice Room Team';
    }
  }

  String get levelEmoji {
    switch (level) {
      case VoiceRoomMembershipLevel.visitor:
        return '👀';
      case VoiceRoomMembershipLevel.familiar:
        return '🫧';
      case VoiceRoomMembershipLevel.regular:
        return '🪐';
      case VoiceRoomMembershipLevel.member:
        return '❤️';
      case VoiceRoomMembershipLevel.circleTeam:
        return '🛡️';
    }
  }

  VoiceRoomMembershipMilestone? milestone(
    VoiceRoomMembershipMilestoneType type,
  ) {
    for (final item in story) {
      if (item.type == type) {
        return item;
      }
    }
    return null;
  }

  bool hasMilestone(VoiceRoomMembershipMilestoneType type) {
    return milestone(type) != null;
  }

  List<VoiceRoomMembershipMilestone> get visibleStory {
    final items = story.where((item) => item.visible).toList();
    items.sort((a, b) => a.happenedAt.compareTo(b.happenedAt));
    return List.unmodifiable(items);
  }

  VoiceRoomMembership copyWith({
    String? roomId,
    String? userId,
    String? userName,
    VoiceRoomMembershipLevel? level,
    DateTime? connectedAt,
    DateTime? lastActiveAt,
    int? visits,
    int? sessionsJoined,
    int? messagesSent,
    int? speakingSessions,
    DateTime? claimedAt,
    bool clearClaimedAt = false,
    bool? showClaimedDate,
    List<VoiceRoomMembershipMilestone>? story,
  }) {
    return VoiceRoomMembership(
      roomId: roomId ?? this.roomId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      level: level ?? this.level,
      connectedAt: connectedAt ?? this.connectedAt,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      visits: visits ?? this.visits,
      sessionsJoined: sessionsJoined ?? this.sessionsJoined,
      messagesSent: messagesSent ?? this.messagesSent,
      speakingSessions: speakingSessions ?? this.speakingSessions,
      claimedAt: clearClaimedAt ? null : claimedAt ?? this.claimedAt,
      showClaimedDate: showClaimedDate ?? this.showClaimedDate,
      story: story ?? this.story,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'roomId': roomId,
      'userId': userId,
      'userName': userName,
      'level': level.name,
      'connectedAt': connectedAt.millisecondsSinceEpoch,
      'lastActiveAt': lastActiveAt.millisecondsSinceEpoch,
      'visits': visits,
      'sessionsJoined': sessionsJoined,
      'messagesSent': messagesSent,
      'speakingSessions': speakingSessions,
      'claimedAt': claimedAt?.millisecondsSinceEpoch,
      'showClaimedDate': showClaimedDate,
      'story': story.map((item) => item.toMap()).toList(),
    };
  }

  factory VoiceRoomMembership.fromMap(Map<String, dynamic> map) {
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

    final rawLevel = map['level'] as String?;
    final level = VoiceRoomMembershipLevel.values.firstWhere(
      (item) => item.name == rawLevel,
      orElse: () => VoiceRoomMembershipLevel.visitor,
    );

    DateTime? claimedAt;
    final rawClaimedAt = map['claimedAt'];

    if (rawClaimedAt is int) {
      claimedAt = DateTime.fromMillisecondsSinceEpoch(rawClaimedAt);
    } else if (rawClaimedAt is num) {
      claimedAt = DateTime.fromMillisecondsSinceEpoch(rawClaimedAt.toInt());
    }

    final rawStory = map['story'];
    final story = <VoiceRoomMembershipMilestone>[];

    if (rawStory is List) {
      for (final item in rawStory) {
        if (item is Map) {
          story.add(
            VoiceRoomMembershipMilestone.fromMap(
              Map<String, dynamic>.from(item),
            ),
          );
        }
      }
    }

    // Backwards compatibility for existing memberships.
    if (story.isEmpty) {
      final connectedAt = readDate(map['connectedAt'], now);

      story.add(
        VoiceRoomMembershipMilestone(
          type: VoiceRoomMembershipMilestoneType.firstDiscovered,
          happenedAt: connectedAt,
        ),
      );

      if (claimedAt != null) {
        story.add(
          VoiceRoomMembershipMilestone(
            type: VoiceRoomMembershipMilestoneType.placeClaimed,
            happenedAt: claimedAt,
          ),
        );
      }
    }

    return VoiceRoomMembership(
      roomId: map['roomId'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? '',
      level: level,
      connectedAt: readDate(map['connectedAt'], now),
      lastActiveAt: readDate(map['lastActiveAt'], now),
      visits: (map['visits'] as num?)?.toInt() ?? 0,
      sessionsJoined: (map['sessionsJoined'] as num?)?.toInt() ?? 0,
      messagesSent: (map['messagesSent'] as num?)?.toInt() ?? 0,
      speakingSessions: (map['speakingSessions'] as num?)?.toInt() ?? 0,
      claimedAt: claimedAt,
      showClaimedDate: map['showClaimedDate'] as bool? ?? true,
      story: List.unmodifiable(story),
    );
  }
}

/// Presentation-only Voice Room identity.
///
/// Engagement counters intentionally do not appear here.
/// Circle Gravity may use internal counters, but users should not be
/// turned into engagement statistics.
class VoiceRoomPersonalPlace {
  final String title;
  final String subtitle;
  final String connectionLabel;
  final DateTime connectedAt;
  final DateTime? claimedAt;
  final bool showClaimedDate;

  const VoiceRoomPersonalPlace({
    required this.title,
    required this.subtitle,
    required this.connectionLabel,
    required this.connectedAt,
    required this.claimedAt,
    required this.showClaimedDate,
  });

  bool get hasClaimedPlace => claimedAt != null;
}

/// Contextual presentation for the Circle Gravity relationship system.
///
/// This is intentionally UI-friendly data. The relationship itself remains
/// stored in [VoiceRoomMembership].
class VoiceRoomGravityPrompt {
  final String title;
  final String message;
  final String actionLabel;
  final bool eligible;

  const VoiceRoomGravityPrompt({
    required this.title,
    required this.message,
    this.actionLabel = 'CLAIM YOUR PLACE',
    required this.eligible,
  });
}

/// Voice Room identity intentionally avoids visible engagement counters.
