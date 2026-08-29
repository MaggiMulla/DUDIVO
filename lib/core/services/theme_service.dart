import 'package:flutter/material.dart';


class ThemeService {

  static ThemeMode mode =
      ThemeMode.system;


  static void setMode(
      ThemeMode value,
  ){

    mode = value;

  }

}
