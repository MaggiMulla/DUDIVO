class VoiceRoomMessage {
  final String id;
  final String roomId;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime createdAt;
  final Map<String, Set<String>> reactions;

  const VoiceRoomMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.createdAt,
    this.reactions = const {},
  });

  VoiceRoomMessage copyWith({
    String? text,
    Map<String, Set<String>>? reactions,
  }) {
    return VoiceRoomMessage(
      id: id,
      roomId: roomId,
      senderId: senderId,
      senderName: senderName,
      text: text ?? this.text,
      createdAt: createdAt,
      reactions: reactions ?? this.reactions,
    );
  }
}
