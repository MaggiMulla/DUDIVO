class MuteService {

  static final Set<String> _muted = {};


  static void mute(
      String id,
  ){

    _muted.add(id);

  }


  static void unmute(
      String id,
  ){

    _muted.remove(id);

  }


  static bool muted(
      String id,
  ){

    return _muted.contains(id);

  }

}
