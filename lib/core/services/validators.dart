class Validators {

  static bool isValidName(
      String value,
  ){

    return value.trim().length >= 2;

  }


  static bool isValidUsername(
      String value,
  ){

    return value.trim().length >= 3;

  }


  static bool isValidMessage(
      String value,
  ){

    return value.trim().isNotEmpty;

  }

}
