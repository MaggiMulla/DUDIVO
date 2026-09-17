class Conversation {

  final String id;
  final String personId;
  final String personName;
  final String lastMessage;
  final DateTime updatedAt;
  final int unreadCount;


  const Conversation({

    required this.id,
    required this.personId,
    required this.personName,
    required this.lastMessage,
    required this.updatedAt,
    required this.unreadCount,

  });

}
