class CommunityTopic {

  final String id;

  final String creatorId;

  final String title;

  final String content;

  final DateTime createdAt;

  final int likes;

  final int comments;


  const CommunityTopic({

    required this.id,

    required this.creatorId,

    required this.title,

    required this.content,

    required this.createdAt,

    this.likes = 0,

    this.comments = 0,

  });


  CommunityTopic copyWith({

    int? likes,

    int? comments,

  }) {

    return CommunityTopic(

      id: id,

      creatorId: creatorId,

      title: title,

      content: content,

      createdAt: createdAt,

      likes: likes ?? this.likes,

      comments: comments ?? this.comments,

    );

  }

}
