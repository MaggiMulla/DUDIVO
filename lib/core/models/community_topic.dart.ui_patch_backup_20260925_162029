class CommunityTopic {
  final String id;
  final String creatorId;
  final String title;
  final String content;
  final DateTime createdAt;
  final int likes;
  final int comments;
  final String? voicePath;
  final bool isCircle;
  final String? circleId;
  final bool isSpotlight;
  final String? promotedBy;
  final bool commentsDisabled;

  const CommunityTopic({
    required this.id,
    required this.creatorId,
    required this.title,
    required this.content,
    required this.createdAt,
    this.likes = 0,
    this.comments = 0,
    this.voicePath,
    this.isCircle = false,
    this.circleId,
    this.isSpotlight = false,
    this.promotedBy,
    this.commentsDisabled = false,
  });

  CommunityTopic copyWith({
    String? title,
    String? content,
    int? likes,
    int? comments,
    String? voicePath,
    bool clearVoicePath = false,
    bool? isCircle,
    String? circleId,
    bool clearCircleId = false,
    bool? isSpotlight,
    String? promotedBy,
    bool clearPromotedBy = false,
    bool? commentsDisabled,
  }) {
    return CommunityTopic(
      id: id,
      creatorId: creatorId,
      title: title ?? this.title,
      content: content ?? this.content,
      createdAt: createdAt,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      voicePath: clearVoicePath ? null : (voicePath ?? this.voicePath),
      isCircle: isCircle ?? this.isCircle,
      circleId: clearCircleId ? null : (circleId ?? this.circleId),
      isSpotlight: isSpotlight ?? this.isSpotlight,
      promotedBy: clearPromotedBy ? null : (promotedBy ?? this.promotedBy),
      commentsDisabled: commentsDisabled ?? this.commentsDisabled,
    );
  }
}
