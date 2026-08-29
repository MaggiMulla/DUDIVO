class ConversationService {

  static final Set<String> _archived =
      {};


  static void archive(
      String id,
  ){

    _archived.add(id);

  }


  static void unarchive(
      String id,
  ){

    _archived.remove(id);

  }


  static bool isArchived(
      String id,
  ){

    return _archived.contains(id);

  }

}
