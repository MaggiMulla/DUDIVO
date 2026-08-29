class FavoriteService {

  static final Set<String> _favorites =
      {};


  static void toggle(
      String userId,
  ){

    if(_favorites.contains(userId)){

      _favorites.remove(userId);

    }else{

      _favorites.add(userId);

    }

  }


  static bool isFavorite(
      String userId,
  ){

    return _favorites.contains(
      userId,
    );

  }


}
