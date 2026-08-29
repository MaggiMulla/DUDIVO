class ReportHistoryService {

  static final List<String> _history = [];


  static void add(
      String value,
  ){

    _history.add(value);

  }


  static List<String> get history =>
      List.unmodifiable(
        _history,
      );

}
