enum VoiceRoomRole { owner, admin, callMod, speaker, listener }

enum VoiceRoomStatus { live, ended }

enum CircleMembershipMode { gravityOnly, gravityAndRequests }

class VoiceRoom {
  final String id;
  final String title;
  final String description;
  final String hostId;
  final String hostName;

  /// Optional legacy/category compatibility field.
  /// Batch 5 UI does not require topics, but Firebase compatibility
  /// keeps this field available for older/newer services.
  final String? topic;

  final bool isPrivate;

  /// Public-Circle membership path.
  ///
  /// Private Circles ignore this setting and continue using their
  /// invitation/access rules.
  final CircleMembershipMode membershipMode;
  final bool slowChatEnabled;
  final VoiceRoomStatus status;
  final DateTime createdAt;

  /// Compatibility participant collections.
  final List<String> speakerIds;
  final List<String> listenerIds;
  final List<String> coHostIds;
  final List<String> coOwnerIds;
  final List<String> callModIds;

  const VoiceRoom({
    required this.id,
    required this.title,
    required this.description,
    required this.hostId,
    required this.hostName,
    this.topic,
    this.isPrivate = false,
    this.membershipMode = CircleMembershipMode.gravityOnly,
    this.slowChatEnabled = false,
    this.status = VoiceRoomStatus.live,
    required this.createdAt,
    this.speakerIds = const [],
    this.listenerIds = const [],
    this.coHostIds = const [],
    this.coOwnerIds = const [],
    this.callModIds = const [],
  });

  List<String> get adminIds =>
      {...coHostIds, ...coOwnerIds}.toList(growable: false);

  int get participantCount {
    final ids = <String>{
      hostId,
      ...speakerIds,
      ...listenerIds,
      ...coHostIds,
      ...coOwnerIds,
      ...callModIds,
    };
    return ids.length;
  }

  int get speakerCount {
    final ids = <String>{hostId, ...speakerIds, ...coHostIds, ...coOwnerIds};
    return ids.length;
  }

  int get listenerCount {
    return listenerIds
        .where(
          (id) =>
              id != hostId &&
              !speakerIds.contains(id) &&
              !coHostIds.contains(id) &&
              !coOwnerIds.contains(id),
        )
        .toSet()
        .length;
  }

  VoiceRoomRole roleFor(String userId) {
    if (userId == hostId) {
      return VoiceRoomRole.owner;
    }

    if (adminIds.contains(userId)) {
      return VoiceRoomRole.admin;
    }

    if (callModIds.contains(userId)) {
      return VoiceRoomRole.callMod;
    }

    if (speakerIds.contains(userId)) {
      return VoiceRoomRole.speaker;
    }

    return VoiceRoomRole.listener;
  }

  static String roleLabel(VoiceRoomRole role) {
    switch (role) {
      case VoiceRoomRole.owner:
        return 'Owner';
      case VoiceRoomRole.admin:
        return 'Admin';
      case VoiceRoomRole.callMod:
        return 'Call Mod';
      case VoiceRoomRole.speaker:
        return 'Panel';
      case VoiceRoomRole.listener:
        return 'Listener';
    }
  }

  String roleLabelFor(String userId) {
    return roleLabel(roleFor(userId));
  }

  bool canModerateCall(String userId) {
    final role = roleFor(userId);
    return role == VoiceRoomRole.owner ||
        role == VoiceRoomRole.admin ||
        role == VoiceRoomRole.callMod;
  }

  bool canManageParticipants(String userId) {
    final role = roleFor(userId);
    return role == VoiceRoomRole.owner || role == VoiceRoomRole.admin;
  }

  bool canManageAdmins(String userId) {
    return roleFor(userId) == VoiceRoomRole.owner;
  }

  bool canManageCallMods(String userId) {
    final role = roleFor(userId);
    return role == VoiceRoomRole.owner || role == VoiceRoomRole.admin;
  }

  bool canEndCircle(String userId) {
    final role = roleFor(userId);
    return role == VoiceRoomRole.owner || role == VoiceRoomRole.admin;
  }

  bool isOwner(String userId) => userId == hostId;

  bool isAdmin(String userId) => adminIds.contains(userId);

  bool isCallMod(String userId) => callModIds.contains(userId);

  VoiceRoom copyWith({
    String? title,
    String? description,
    String? hostId,
    String? hostName,
    String? topic,
    bool? isPrivate,
    CircleMembershipMode? membershipMode,
    bool? slowChatEnabled,
    VoiceRoomStatus? status,
    DateTime? createdAt,
    List<String>? speakerIds,
    List<String>? listenerIds,
    List<String>? coHostIds,
    List<String>? coOwnerIds,
    List<String>? callModIds,
  }) {
    return VoiceRoom(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      topic: topic ?? this.topic,
      isPrivate: isPrivate ?? this.isPrivate,
      membershipMode: membershipMode ?? this.membershipMode,
      slowChatEnabled: slowChatEnabled ?? this.slowChatEnabled,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      speakerIds: speakerIds ?? this.speakerIds,
      listenerIds: listenerIds ?? this.listenerIds,
      coHostIds: coHostIds ?? this.coHostIds,
      coOwnerIds: coOwnerIds ?? this.coOwnerIds,
      callModIds: callModIds ?? this.callModIds,
    );
  }
}

class VoiceRoomParticipant {
  final String userId;
  final String name;
  final VoiceRoomRole role;
  final bool muted;
  final bool handRaised;
  final DateTime joinedAt;

  const VoiceRoomParticipant({
    required this.userId,
    required this.name,
    required this.role,
    this.muted = true,
    this.handRaised = false,
    required this.joinedAt,
  });

  VoiceRoomParticipant copyWith({
    String? name,
    VoiceRoomRole? role,
    bool? muted,
    bool? handRaised,
    DateTime? joinedAt,
  }) {
    return VoiceRoomParticipant(
      userId: userId,
      name: name ?? this.name,
      role: role ?? this.role,
      muted: muted ?? this.muted,
      handRaised: handRaised ?? this.handRaised,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }
}

class VoiceRoomChatMessage {
  final String id;
  final String roomId;
  final String userId;
  final String userName;
  final String text;
  final DateTime createdAt;
  final Map<String, List<String>> reactions;

  const VoiceRoomChatMessage({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.userName,
    required this.text,
    required this.createdAt,
    this.reactions = const {},
  });

  VoiceRoomChatMessage copyWith({Map<String, List<String>>? reactions}) {
    return VoiceRoomChatMessage(
      id: id,
      roomId: roomId,
      userId: userId,
      userName: userName,
      text: text,
      createdAt: createdAt,
      reactions: reactions ?? this.reactions,
    );
  }
}

class VoiceRoomReaction {
  final String messageId;
  final String userId;
  final String emoji;

  const VoiceRoomReaction({
    required this.messageId,
    required this.userId,
    required this.emoji,
  });
}
