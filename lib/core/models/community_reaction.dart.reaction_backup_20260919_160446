class CommunityReaction {
  final String id;
  final String topicId;
  final String userId;
  final String reaction;

  /// Null means this reaction belongs to the post.
  /// Non-null means this reaction belongs to a comment.
  final String? commentId;

  const CommunityReaction({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.reaction,
    this.commentId,
  });
}
