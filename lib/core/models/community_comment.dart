class CommunityComment {
  final String id;
  final String topicId;
  final String userId;
  final String text;
  final DateTime createdAt;
  final String? voicePath;
  final Map<String, List<String>> reactions;

  const CommunityComment({
    required this.id,
    required this.topicId,
    required this.userId,
    required this.text,
    required this.createdAt,
    this.voicePath,
    this.reactions = const {},
  });

  CommunityComment copyWith({
    String? id,
    String? topicId,
    String? userId,
    String? text,
    DateTime? createdAt,
    String? voicePath,
    Map<String, List<String>>? reactions,
  }) {
    return CommunityComment(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      userId: userId ?? this.userId,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      voicePath: voicePath ?? this.voicePath,
      reactions: reactions ?? this.reactions,
    );
  }
}
