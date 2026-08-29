class FollowService {

  static final Set<String> _following =
      {};


  static void follow(
      String userId,
  ){

    _following.add(
      userId,
    );

  }


  static void unfollow(
      String userId,
  ){

    _following.remove(
      userId,
    );

  }


  static bool following(
      String userId,
  ){

    return _following.contains(
      userId,
    );

  }

}
