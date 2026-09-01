import 'package:flutter/material.dart';

import '../../core/models/person.dart';
import '../../core/models/user_profile.dart';
import '../../core/services/profile_service.dart';
import 'profile_page.dart';

class ProfileNavigation {
  ProfileNavigation._();

  /// Opens another user's profile safely using their user ID.
  static Future<void> open(BuildContext context, String userId) async {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ProfilePage(editable: false, profileUserId: normalizedUserId),
      ),
    );
  }

  static Future<void> openUserId(BuildContext context, String userId) async {
    final normalizedId = userId.trim();

    if (normalizedId.isEmpty) {
      _showUnavailable(context);
      return;
    }

    try {
      final profile = await ProfileService.instance.getProfile(normalizedId);

      if (!context.mounted) {
        return;
      }

      if (profile == null) {
        _showUnavailable(context);
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProfilePage(editable: false, initialProfile: profile),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        _showUnavailable(
          context,
          message: 'Could not open this profile right now.',
        );
      }
    }
  }

  static Future<void> openProfile(
    BuildContext context,
    UserProfile profile,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfilePage(editable: false, initialProfile: profile),
      ),
    );
  }

  static Future<void> openPerson(BuildContext context, Person person) async {
    await openUserId(context, person.id);
  }

  static void _showUnavailable(
    BuildContext context, {
    String message = 'This profile is not available yet.',
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }
}
