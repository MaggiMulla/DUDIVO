class AppStateService {

  static bool firstLaunch = true;


  static void completeFirstLaunch(){

    firstLaunch = false;

  }


  static void reset(){

    firstLaunch = true;

  }

}
