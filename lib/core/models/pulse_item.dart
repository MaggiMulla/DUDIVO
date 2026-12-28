enum PulseType { activity, notification, circle, social, achievement, system }

class PulseItem {
  final String id;
  final String userId;

  final PulseType type;

  final String title;
  final String message;

  /// Optional source identity.
  final String? actorId;
  final String? actorName;

  /// Optional Voice Room / room connection.
  final String? roomId;

  /// Optional deep-link target.
  final String? targetId;

  /// Flexible metadata for future features.
  final Map<String, dynamic> data;

  final DateTime createdAt;
  final bool read;

  /// Normalized action used by Pulse deep-link routing.
  String get action => data['action']?.toString().trim().toLowerCase() ?? '';

  /// Optional explicit destination independent of actor identity.
  String get destination =>
      data['destination']?.toString().trim().toLowerCase() ?? '';

  bool get hasRoomDestination =>
      destination == 'room' ||
      destination == 'circle' ||
      (roomId?.trim().isNotEmpty ?? false);

  bool get hasProfileDestination =>
      destination == 'profile' || (actorId?.trim().isNotEmpty ?? false);

  const PulseItem({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.message,
    this.actorId,
    this.actorName,
    this.roomId,
    this.targetId,
    this.data = const {},
    required this.createdAt,
    this.read = false,
  });

  PulseItem copyWith({
    String? id,
    String? userId,
    PulseType? type,
    String? title,
    String? message,
    String? actorId,
    String? actorName,
    String? roomId,
    String? targetId,
    Map<String, dynamic>? data,
    DateTime? createdAt,
    bool? read,
  }) {
    return PulseItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      title: title ?? this.title,
      message: message ?? this.message,
      actorId: actorId ?? this.actorId,
      actorName: actorName ?? this.actorName,
      roomId: roomId ?? this.roomId,
      targetId: targetId ?? this.targetId,
      data: data ?? this.data,
      createdAt: createdAt ?? this.createdAt,
      read: read ?? this.read,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'userId': userId,
      'type': type.name,
      'title': title,
      'message': message,
      'actorId': actorId,
      'actorName': actorName,
      'roomId': roomId,
      'targetId': targetId,
      'data': data,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'read': read,
    };
  }

  factory PulseItem.fromMap(String id, Map<Object?, Object?> map) {
    final rawType = map['type']?.toString();

    final type = PulseType.values.firstWhere(
      (item) => item.name == rawType,
      orElse: () => PulseType.activity,
    );

    final rawData = map['data'];

    final data = rawData is Map
        ? Map<String, dynamic>.from(
            rawData.map((key, value) => MapEntry(key.toString(), value)),
          )
        : <String, dynamic>{};

    return PulseItem(
      id: id,
      userId: map['userId']?.toString() ?? '',
      type: type,
      title: map['title']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
      actorId: map['actorId']?.toString(),
      actorName: map['actorName']?.toString(),
      roomId: map['roomId']?.toString(),
      targetId: map['targetId']?.toString(),
      data: data,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['createdAt']?.toString() ?? '') ?? 0,
      ),
      read: map['read'] == true,
    );
  }
}
