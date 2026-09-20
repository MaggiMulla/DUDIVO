class CommunityComment {
  final String id;
  final String topicId;
  final String userId;
  final String text;
  final DateTime createdAt;
  final String? voicePath;

  /// Null for a top-level comment.
  /// Contains the parent comment ID for a reply.
  final String? parentId;

  const CommunityComment({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.text,
    required this.createdAt,
    this.voicePath,
    this.parentId,
  });
}
