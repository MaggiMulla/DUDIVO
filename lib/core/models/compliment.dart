class Compliment {
  final String id;
  final String senderId;
  final String senderName;
  final String recipientId;
  final String message;
  final DateTime createdAt;
  final bool read;

  const Compliment({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.recipientId,
    required this.message,
    required this.createdAt,
    this.read = false,
  });

  Compliment copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? recipientId,
    String? message,
    DateTime? createdAt,
    bool? read,
  }) {
    return Compliment(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      recipientId: recipientId ?? this.recipientId,
      message: message ?? this.message,
      createdAt: createdAt ?? this.createdAt,
      read: read ?? this.read,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'senderId': senderId,
      'senderName': senderName,
      'recipientId': recipientId,
      'message': message,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'read': read,
    };
  }

  factory Compliment.fromMap(
    String id,
    Map<Object?, Object?> map,
  ) {
    return Compliment(
      id: id,
      senderId: map['senderId']?.toString() ?? '',
      senderName: map['senderName']?.toString() ?? '',
      recipientId: map['recipientId']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        int.tryParse(map['createdAt']?.toString() ?? '') ?? 0,
      ),
      read: map['read'] == true,
    );
  }
}
