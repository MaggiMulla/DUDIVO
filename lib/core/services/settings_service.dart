class SettingsService {

  static bool darkMode = false;

  static bool notifications = true;

  static bool sound = true;


  static void toggleDarkMode(){

    darkMode = !darkMode;

  }


  static void toggleNotifications(){

    notifications = !notifications;

  }


  static void toggleSound(){

    sound = !sound;

  }

}
