import 'package:flutter/material.dart';

import '../../core/models/user_profile.dart';
import 'profile_page.dart';

class ProfileRoutes {
  ProfileRoutes._();

  static const profile = '/profile';

  static Route<dynamic>? onGenerateRoute(
    RouteSettings settings,
  ) {
    if (settings.name == profile) {
      final arguments = settings.arguments;

      if (arguments is UserProfile) {
        return MaterialPageRoute(
          builder: (_) => ProfilePage(
            editable: false,
            initialProfile: arguments,
          ),
          settings: settings,
        );
      }

      if (arguments is String) {
        return MaterialPageRoute(
          builder: (_) => ProfilePage(
            editable: false,
            profileUserId: arguments,
          ),
          settings: settings,
        );
      }

      return MaterialPageRoute(
        builder: (_) => const ProfilePage(),
        settings: settings,
      );
    }

    return null;
  }
}
