class ActivityService {

  static final List<String> _activities = [];


  static void add(
      String activity,
  ){

    _activities.insert(
      0,
      activity,
    );

  }


  static List<String> get activities =>
      List.unmodifiable(
        _activities,
      );


  static void clear(){

    _activities.clear();

  }

}
