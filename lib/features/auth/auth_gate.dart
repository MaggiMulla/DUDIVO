import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';
import '../profile/profile_page.dart';
import 'auth_page.dart';

class AuthGate extends StatelessWidget {
  final Widget? authenticatedHome;

  const AuthGate({
    super.key,
    this.authenticatedHome,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream:
          AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child:
                  CircularProgressIndicator(),
            ),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const AuthPage();
        }

        return FutureBuilder(
          future:
              ProfileService.instance.ensureProfile(
            displayName: user.displayName,
          ),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const Scaffold(
                body: Center(
                  child:
                      CircularProgressIndicator(),
                ),
              );
            }

            if (authenticatedHome != null) {
              return authenticatedHome!;
            }

            return const ProfilePage();
          },
        );
      },
    );
  }
}
