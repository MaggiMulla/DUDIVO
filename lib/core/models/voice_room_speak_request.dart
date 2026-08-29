enum VoiceRoomSpeakRequestStatus {
  pending,
  approved,
  declined,
  cancelled,
}

class VoiceRoomSpeakRequest {
  final String id;
  final String roomId;
  final String userId;
  final String userName;
  final VoiceRoomSpeakRequestStatus status;
  final DateTime createdAt;

  const VoiceRoomSpeakRequest({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.userName,
    this.status = VoiceRoomSpeakRequestStatus.pending,
    required this.createdAt,
  });

  VoiceRoomSpeakRequest copyWith({
    VoiceRoomSpeakRequestStatus? status,
  }) {
    return VoiceRoomSpeakRequest(
      id: id,
      roomId: roomId,
      userId: userId,
      userName: userName,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}
