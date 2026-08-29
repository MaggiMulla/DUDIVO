import 'package:firebase_auth/firebase_auth.dart';

import 'block_service.dart';

class PrivacyService {
  static bool profileVisible = true;
  static bool showOnlineStatus = true;
  static bool allowMessages = true;

  static final Set<String> _blockedUsers =
      <String>{};

  static bool isBlocked(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return false;
    }

    return _blockedUsers.contains(id);
  }

  static void block(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    _blockedUsers.add(id);

    final user =
        FirebaseAuth.instance.currentUser;

    if (user != null) {
      BlockService.block(
        user.uid,
        id,
      );
    }
  }

  static void unblock(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    _blockedUsers.remove(id);

    final user =
        FirebaseAuth.instance.currentUser;

    if (user != null) {
      BlockService.unblock(
        user.uid,
        id,
      );
    }
  }

  static List<String> get blockedUsers =>
      List.unmodifiable(
        _blockedUsers.toList(),
      );

  static void clearBlockedUsers() {
    _blockedUsers.clear();
  }

  static void reset() {
    profileVisible = true;
    showOnlineStatus = true;
    allowMessages = true;
    _blockedUsers.clear();
  }

  static Future<void> initializeCurrentUser() async {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    await BlockService.initializeCurrentUser();

    _blockedUsers
      ..clear()
      ..addAll(
        BlockService.allFor(user.uid),
      );
  }
}
