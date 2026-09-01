import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class EchoService {
  EchoService._();

  static final Map<String, Set<String>> _echoes = <String, Set<String>>{};

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static Set<String> _for(String userId) {
    return _echoes.putIfAbsent(userId, () => <String>{});
  }

  static DatabaseReference _ref(String userId) {
    return _database.ref('echoes/$userId');
  }

  static void add(String userId, String echoUserId) {
    final owner = userId.trim();
    final echo = echoUserId.trim();

    if (owner.isEmpty || echo.isEmpty || owner == echo) {
      return;
    }

    _for(owner).add(echo);
    _for(echo).add(owner);

    _ref(owner).child(echo).set(true).catchError((_) {});
    _ref(echo).child(owner).set(true).catchError((_) {});
  }

  static void remove(String userId, String echoUserId) {
    final owner = userId.trim();
    final echo = echoUserId.trim();

    if (owner.isEmpty || echo.isEmpty) {
      return;
    }

    _for(owner).remove(echo);
    _for(echo).remove(owner);

    _ref(owner).child(echo).remove().catchError((_) {});
    _ref(echo).child(owner).remove().catchError((_) {});
  }

  static bool exists(String userId, String echoUserId) {
    return _for(userId.trim()).contains(echoUserId.trim());
  }

  static List<String> allFor(String userId) {
    final values = _for(userId.trim()).toList()..sort();

    return List.unmodifiable(values);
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

    _echoes[user.uid] = values;
  }
}
