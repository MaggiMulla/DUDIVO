enum VoiceRoomSpeakRequestStatus {
  pending,
  approved,
  rejected,
}

class VoiceRoomSpeakRequest {
  final String id;
  final String roomId;
  final String userId;
  final String userName;
  final DateTime createdAt;
  final VoiceRoomSpeakRequestStatus status;

  const VoiceRoomSpeakRequest({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.userName,
    required this.createdAt,
    this.status = VoiceRoomSpeakRequestStatus.pending,
  });

  VoiceRoomSpeakRequest copyWith({
    VoiceRoomSpeakRequestStatus? status,
  }) {
    return VoiceRoomSpeakRequest(
      id: id,
      roomId: roomId,
      userId: userId,
      userName: userName,
      createdAt: createdAt,
      status: status ?? this.status,
    );
  }
}
