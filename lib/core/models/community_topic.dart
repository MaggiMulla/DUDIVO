
class CommunityTopic {
  final String id;
  final String creatorId;
  final String title;
  final String content;
  final DateTime createdAt;
  final int likes;
  final int comments;

  /// Local Android path for an optional voice note.
  /// The note can be listened to by everyone, but only Premium users
  /// can create one.
  final String? voicePath;

  /// True when this feed item represents a Circle.
  final bool isCircle;
  final String? circleId;

  /// Coin-funded DUDIVO Spotlight state.
  final bool isSpotlight;
  final String? promotedBy;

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
    );
  }
}
