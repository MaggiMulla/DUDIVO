class Presence {
  final String userId;
  final bool online;
  final DateTime? updatedAt;

  const Presence({
    required this.userId,
    required this.online,
    this.updatedAt,
  });

  factory Presence.fromMap(
    String userId,
    Map<String, dynamic> map,
  ) {
    final rawUpdatedAt = map['updatedAt'];

    DateTime? updatedAt;

    if (rawUpdatedAt is int) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(
        rawUpdatedAt,
        isUtc: true,
      );
    } else if (rawUpdatedAt is double) {
      updatedAt = DateTime.fromMillisecondsSinceEpoch(
        rawUpdatedAt.toInt(),
        isUtc: true,
      );
    } else if (rawUpdatedAt is String) {
      updatedAt = DateTime.tryParse(rawUpdatedAt);
    }

    return Presence(
      userId: userId,
      online: map['online'] == true,
      updatedAt: updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'userId': userId,
      'online': online,
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
    };
  }

  Presence copyWith({
    String? userId,
    bool? online,
    DateTime? updatedAt,
  }) {
    return Presence(
      userId: userId ?? this.userId,
      online: online ?? this.online,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
