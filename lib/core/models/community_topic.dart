enum CommentRestriction { everyone, favourites, favOf, specificPeople }

class CommunityTopic {
  final String id;
  final String creatorId;
  final String title;
  final String? shareCode;
  final String content;
  final DateTime createdAt;
  final int likes;
  final int comments;
  final String? voicePath;
  final bool isVoiceRoom;
  final String? voiceRoomId;
  final bool isSpotlight;
  final String? promotedBy;
  final bool commentsDisabled;

  /// Controls who can comment on this post.
  final CommentRestriction commentRestriction;

  /// Used when [commentRestriction] is [CommentRestriction.specificPeople].
  final List<String> allowedCommenterIds;

  const CommunityTopic({
    required this.id,
    required this.creatorId,
    required this.title,
    this.shareCode,
    required this.content,
    required this.createdAt,
    this.likes = 0,
    this.comments = 0,
    this.voicePath,
    this.isVoiceRoom = false,
    this.voiceRoomId,
    this.isSpotlight = false,
    this.promotedBy,
    this.commentsDisabled = false,
    this.commentRestriction = CommentRestriction.everyone,
    this.allowedCommenterIds = const [],
  });

  CommunityTopic copyWith({
    String? title,
    String? shareCode,
    String? content,
    int? likes,
    int? comments,
    String? voicePath,
    bool clearVoicePath = false,
    bool? isVoiceRoom,
    String? voiceRoomId,
    bool clearVoiceRoomId = false,
    bool? isSpotlight,
    String? promotedBy,
    bool clearPromotedBy = false,
    bool? commentsDisabled,
    CommentRestriction? commentRestriction,
    List<String>? allowedCommenterIds,
  }) {
    return CommunityTopic(
      id: id,
      creatorId: creatorId,
      title: title ?? this.title,
      shareCode: shareCode ?? this.shareCode,
      content: content ?? this.content,
      createdAt: createdAt,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      voicePath: clearVoicePath ? null : (voicePath ?? this.voicePath),
      isVoiceRoom: isVoiceRoom ?? this.isVoiceRoom,
      voiceRoomId: clearVoiceRoomId ? null : (voiceRoomId ?? this.voiceRoomId),
      isSpotlight: isSpotlight ?? this.isSpotlight,
      promotedBy: clearPromotedBy ? null : (promotedBy ?? this.promotedBy),
      commentsDisabled: commentsDisabled ?? this.commentsDisabled,
      commentRestriction: commentRestriction ?? this.commentRestriction,
      allowedCommenterIds: allowedCommenterIds ?? this.allowedCommenterIds,
    );
  }
}
