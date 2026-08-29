class EventService {

  static final List<String> _events = [];


  static void add(
      String event,
  ){

    _events.add(event);

  }


  static List<String> get events =>
      List.unmodifiable(
        _events,
      );


  static void clear(){

    _events.clear();

  }

}
