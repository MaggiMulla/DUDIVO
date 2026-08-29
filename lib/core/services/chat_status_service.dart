class ChatStatusService {

  static final Map<String,bool> _typing =
      {};


  static void setTyping(
      String conversationId,
      bool value,
  ){

    _typing[conversationId] =
        value;

  }


  static bool isTyping(
      String conversationId,
  ){

    return _typing[conversationId] ??
        false;

  }

}
