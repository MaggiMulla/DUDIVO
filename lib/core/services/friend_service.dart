import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class FriendService {
  static final Map<String, Set<String>> _friends =
      <String, Set<String>>{};

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static Set<String> _for(String userId) {
    return _friends.putIfAbsent(userId, () => <String>{});
  }

  static DatabaseReference _ref(String userId) {
    return _database.ref('friends/$userId');
  }

  static void add(String userId, String friendId) {
    final owner = userId.trim();
    final friend = friendId.trim();

    if (owner.isEmpty || friend.isEmpty || owner == friend) {
      return;
    }

    _for(owner).add(friend);
    _for(friend).add(owner);

    _ref(owner).child(friend).set(true).catchError((_) {});
    _ref(friend).child(owner).set(true).catchError((_) {});
  }

  static void remove(String userId, String friendId) {
    final owner = userId.trim();
    final friend = friendId.trim();

    if (owner.isEmpty || friend.isEmpty) {
      return;
    }

    _for(owner).remove(friend);
    _for(friend).remove(owner);

    _ref(owner).child(friend).remove().catchError((_) {});
    _ref(friend).child(owner).remove().catchError((_) {});
  }

  static bool exists(String userId, String friendId) {
    return _for(userId.trim()).contains(friendId.trim());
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
      final raw = Map<Object?, Object?>.from(
        snapshot.value as Map,
      );

      for (final entry in raw.entries) {
        if (entry.key != null && entry.value == true) {
          values.add(entry.key.toString());
        }
      }
    }

    _friends[user.uid] = values;
  }
}
