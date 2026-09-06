import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class BlockService {
  static final Map<String, Set<String>> _blocked = <String, Set<String>>{};

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static Set<String> _for(String userId) {
    return _blocked.putIfAbsent(userId, () => <String>{});
  }

  static DatabaseReference _ref(String userId) {
    return _database.ref('blocks/$userId');
  }

  static void block(String userId, String blockedUserId) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty || owner == blocked) {
      return;
    }

    _for(owner).add(blocked);

    _ref(owner).child(blocked).set(true).catchError((_) {});
  }

  static void unblock(String userId, String blockedUserId) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty) {
      return;
    }

    _for(owner).remove(blocked);

    _ref(owner).child(blocked).remove().catchError((_) {});
  }

  static bool isBlocked(String userId, String blockedUserId) {
    return _for(userId.trim()).contains(blockedUserId.trim());
  }

  /// Returns true when either user has blocked the other.
  static bool hasBlockBetween(String firstUserId, String secondUserId) {
    final first = firstUserId.trim();
    final second = secondUserId.trim();

    if (first.isEmpty || second.isEmpty || first == second) {
      return false;
    }

    return isBlocked(first, second) || isBlocked(second, first);
  }

  /// Returns whether two users may interact.
  ///
  /// A block in either direction prevents interaction.
  static bool canInteract(String firstUserId, String secondUserId) {
    final first = firstUserId.trim();
    final second = secondUserId.trim();

    if (first.isEmpty || second.isEmpty || first == second) {
      return false;
    }

    return !hasBlockBetween(first, second);
  }

  static List<String> allFor(String userId) {
    return List.unmodifiable(_for(userId.trim()));
  }

  static Future<void> initializeCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final snapshot = await _ref(user.uid).get();

    final values = <String>{};

    if (snapshot.value is Map) {
      final raw = Map<Object?, Object?>.from(snapshot.value as Map);

      for (final entry in raw.entries) {
        if (entry.key != null && entry.value == true) {
          values.add(entry.key.toString());
        }
      }
    }

    _blocked[user.uid] = values;
  }
}
