
class CommunityComment {
  final String id;
  final String topicId;
  final String userId;
  final String text;
  final DateTime createdAt;

  /// Optional Premium-created voice reply.
  final String? voicePath;

  const CommunityComment({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.text,
    required this.createdAt,
    this.voicePath,
  });
}
