class FavoriteMessageService {

  static final Set<String> _messages =
      {};


  static void add(
      String id,
  ){

    _messages.add(
      id,
    );

  }


  static void remove(
      String id,
  ){

    _messages.remove(
      id,
    );

  }


  static bool exists(
      String id,
  ){

    return _messages.contains(
      id,
    );

  }

}
