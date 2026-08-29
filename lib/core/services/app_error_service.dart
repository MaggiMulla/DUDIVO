class AppErrorService {

  static String? lastError;


  static void set(
      String error,
  ){

    lastError = error;

  }


  static void clear(){

    lastError = null;

  }

}
