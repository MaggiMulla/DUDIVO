class IdService {

  static String generate(
      String prefix,
  ){

    return '$prefix-${DateTime.now().millisecondsSinceEpoch}';

  }

}
