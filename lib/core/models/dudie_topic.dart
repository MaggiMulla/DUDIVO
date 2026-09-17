enum DudiePostType {

  topic,

  guideline,

  announcement,

}


class DudieTopic {

  final String id;

  final String title;

  final String content;

  final DudiePostType type;

  final DateTime createdAt;

  final bool active;


  const DudieTopic({

    required this.id,

    required this.title,

    required this.content,

    required this.type,

    required this.createdAt,

    required this.active,

  });

}
