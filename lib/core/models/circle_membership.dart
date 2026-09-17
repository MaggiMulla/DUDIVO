enum CircleMembershipLevel { visitor, familiar, regular, member, circleTeam }

enum CircleStoryMilestoneType {
  firstDiscovered,
  placeClaimed,
  memberAnniversary,
  firstHostedSession,
  becameCircleTeam,
}

class CircleStoryMilestone {
  final CircleStoryMilestoneType type;
  final DateTime happenedAt;

  /// Whether this milestone can be shown to other Circle users.
  ///
  /// Circle Team role visibility inside a Circle is controlled separately.
  /// This only controls historical Circle Story visibility.
  final bool visible;

  const CircleStoryMilestone({
    required this.type,
    required this.happenedAt,
    this.visible = true,
  });

  String get title {
    switch (type) {
      case CircleStoryMilestoneType.firstDiscovered:
        return 'First discovered';
      case CircleStoryMilestoneType.placeClaimed:
        return 'Place claimed';
      case CircleStoryMilestoneType.memberAnniversary:
        return 'Member anniversary';
      case CircleStoryMilestoneType.firstHostedSession:
        return 'First hosted session';
      case CircleStoryMilestoneType.becameCircleTeam:
        return 'Became Circle Team';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type.name,
      'happenedAt': happenedAt.millisecondsSinceEpoch,
      'visible': visible,
    };
  }

  factory CircleStoryMilestone.fromMap(Map<String, dynamic> map) {
    final rawType = map['type'] as String?;
    final type = CircleStoryMilestoneType.values.firstWhere(
      (item) => item.name == rawType,
      orElse: () => CircleStoryMilestoneType.firstDiscovered,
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

    return CircleStoryMilestone(
      type: type,
      happenedAt: happenedAt,
      visible: map['visible'] as bool? ?? true,
    );
  }

  CircleStoryMilestone copyWith({
    CircleStoryMilestoneType? type,
    DateTime? happenedAt,
    bool? visible,
  }) {
    return CircleStoryMilestone(
      type: type ?? this.type,
      happenedAt: happenedAt ?? this.happenedAt,
      visible: visible ?? this.visible,
    );
  }
}

class CircleMembership {
  final String roomId;
  final String userId;
  final String userName;

  final CircleMembershipLevel level;

  /// First meaningful discovery of this Circle.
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

  /// Cumulative active time spent inside this specific Circle.
  ///
  /// This is not a public engagement score. It exists for Circle
  /// continuity and the user's Circle Story.
  final int timeSpentSeconds;

  /// Explicit membership consent moment.
  final DateTime? claimedAt;

  /// Owner-only override:
  ///
  /// If false, the user can still see their own claimed date and the
  /// Circle Owner can see it, but Admins/others cannot.
  final bool showClaimedDate;

  /// Circle Story history.
  final List<CircleStoryMilestone> story;

  const CircleMembership({
    required this.roomId,
    required this.userId,
    required this.userName,
    this.level = CircleMembershipLevel.visitor,
    required this.connectedAt,
    required this.lastActiveAt,
    this.visits = 0,
    this.sessionsJoined = 0,
    this.messagesSent = 0,
    this.speakingSessions = 0,
    this.timeSpentSeconds = 0,
    this.claimedAt,
    this.showClaimedDate = true,
    this.story = const [],
  });

  bool get isVisitor => level == CircleMembershipLevel.visitor;
  bool get isFamiliar => level == CircleMembershipLevel.familiar;
  bool get isRegular => level == CircleMembershipLevel.regular;
  bool get isMember => level == CircleMembershipLevel.member;
  bool get isCircleTeam => level == CircleMembershipLevel.circleTeam;

  bool get hasClaimedPlace => claimedAt != null;

  String get levelLabel {
    switch (level) {
      case CircleMembershipLevel.visitor:
        return 'Visitor';
      case CircleMembershipLevel.familiar:
        return 'Familiar';
      case CircleMembershipLevel.regular:
        return 'Regular';
      case CircleMembershipLevel.member:
        return 'Member';
      case CircleMembershipLevel.circleTeam:
        return 'Circle Team';
    }
  }

  String get levelEmoji {
    switch (level) {
      case CircleMembershipLevel.visitor:
        return '👀';
      case CircleMembershipLevel.familiar:
        return '🫧';
      case CircleMembershipLevel.regular:
        return '🪐';
      case CircleMembershipLevel.member:
        return '❤️';
      case CircleMembershipLevel.circleTeam:
        return '🛡️';
    }
  }

  CircleStoryMilestone? milestone(CircleStoryMilestoneType type) {
    for (final item in story) {
      if (item.type == type) {
        return item;
      }
    }
    return null;
  }

  bool hasMilestone(CircleStoryMilestoneType type) {
    return milestone(type) != null;
  }

  List<CircleStoryMilestone> get visibleStory {
    final items = story.where((item) => item.visible).toList();
    items.sort((a, b) => a.happenedAt.compareTo(b.happenedAt));
    return List.unmodifiable(items);
  }

  CircleMembership copyWith({
    String? roomId,
    String? userId,
    String? userName,
    CircleMembershipLevel? level,
    DateTime? connectedAt,
    DateTime? lastActiveAt,
    int? visits,
    int? sessionsJoined,
    int? messagesSent,
    int? speakingSessions,
    int? timeSpentSeconds,
    DateTime? claimedAt,
    bool clearClaimedAt = false,
    bool? showClaimedDate,
    List<CircleStoryMilestone>? story,
  }) {
    return CircleMembership(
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
      timeSpentSeconds: timeSpentSeconds ?? this.timeSpentSeconds,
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
      'timeSpentSeconds': timeSpentSeconds,
      'claimedAt': claimedAt?.millisecondsSinceEpoch,
      'showClaimedDate': showClaimedDate,
      'story': story.map((item) => item.toMap()).toList(),
    };
  }

  factory CircleMembership.fromMap(Map<String, dynamic> map) {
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
    final level = CircleMembershipLevel.values.firstWhere(
      (item) => item.name == rawLevel,
      orElse: () => CircleMembershipLevel.visitor,
    );

    DateTime? claimedAt;
    final rawClaimedAt = map['claimedAt'];

    if (rawClaimedAt is int) {
      claimedAt = DateTime.fromMillisecondsSinceEpoch(rawClaimedAt);
    } else if (rawClaimedAt is num) {
      claimedAt = DateTime.fromMillisecondsSinceEpoch(rawClaimedAt.toInt());
    }

    final rawStory = map['story'];
    final story = <CircleStoryMilestone>[];

    if (rawStory is List) {
      for (final item in rawStory) {
        if (item is Map) {
          story.add(
            CircleStoryMilestone.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    // Backwards compatibility for existing memberships.
    if (story.isEmpty) {
      final connectedAt = readDate(map['connectedAt'], now);

      story.add(
        CircleStoryMilestone(
          type: CircleStoryMilestoneType.firstDiscovered,
          happenedAt: connectedAt,
        ),
      );

      if (claimedAt != null) {
        story.add(
          CircleStoryMilestone(
            type: CircleStoryMilestoneType.placeClaimed,
            happenedAt: claimedAt,
          ),
        );
      }
    }

    return CircleMembership(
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
      timeSpentSeconds: (map['timeSpentSeconds'] as num?)?.toInt() ?? 0,
      claimedAt: claimedAt,
      showClaimedDate: map['showClaimedDate'] as bool? ?? true,
      story: List.unmodifiable(story),
    );
  }
}

/// Presentation-only Circle identity.
///
/// Engagement counters intentionally do not appear here.
/// Circle Gravity may use internal counters, but users should not be
/// turned into engagement statistics.
class CirclePersonalPlace {
  final String title;
  final String subtitle;
  final String connectionLabel;
  final DateTime connectedAt;
  final DateTime? claimedAt;
  final bool showClaimedDate;

  const CirclePersonalPlace({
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
/// stored in [CircleMembership].
class CircleGravityPrompt {
  final String title;
  final String message;
  final String actionLabel;
  final bool eligible;

  const CircleGravityPrompt({
    required this.title,
    required this.message,
    this.actionLabel = 'CLAIM YOUR PLACE',
    required this.eligible,
  });
}

/// Circle identity intentionally avoids visible engagement counters.
