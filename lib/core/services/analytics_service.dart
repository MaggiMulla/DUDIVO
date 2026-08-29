class AnalyticsService {

  static final Map<String,int> _events = {};


  static void track(
      String name,
  ){

    _events[name] =
        (_events[name] ?? 0) + 1;

  }


  static int count(
      String name,
  ){

    return _events[name] ?? 0;

  }

}
