class IdGenerator {

  static String create(
      String prefix,
  ){

    return '$prefix-${DateTime.now().millisecondsSinceEpoch}';

  }

}
