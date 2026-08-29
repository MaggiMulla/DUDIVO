import 'package:flutter/material.dart';

import 'profile_page.dart';

class ProfileRoutes {
  ProfileRoutes._();

  static const profile = '/profile';

  static Route<dynamic>? onGenerateRoute(
    RouteSettings settings,
  ) {
    if (settings.name == profile) {
      return MaterialPageRoute(
        builder: (_) => const ProfilePage(),
        settings: settings,
      );
    }

    return null;
  }
}
