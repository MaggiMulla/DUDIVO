class ValidationService {

  static bool validName(
      String value,
  ){

    return value.trim().length >= 2;

  }


  static bool validUsername(
      String value,
  ){

    return value.trim().isNotEmpty;

  }


  static bool validMessage(
      String value,
  ){

    return value.trim().isNotEmpty;

  }

}
