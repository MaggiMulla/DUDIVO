import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class PresenceService {
  PresenceService._();

  static final PresenceService instance = PresenceService._();

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static final Map<String, bool> _online = <String, bool>{};

  static DatabaseReference _presenceRef(String userId) {
    return _database.ref('presence/$userId');
  }

  static void setOnline(String userId, bool online) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    _online[id] = online;
  }

  static bool isOnline(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return false;
    }

    return _online[id] ?? false;
  }

  static Map<String, bool> all() {
    return Map<String, bool>.unmodifiable(_online);
  }

  static void remove(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    _online.remove(id);
  }

  static void clear() {
    _online.clear();
  }

  static Future<void> syncCurrentUser(bool online) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final uid = user.uid;

    setOnline(uid, online);

    await _presenceRef(uid).update({
      'userId': uid,
      'online': online,
      'updatedAt': ServerValue.timestamp,
    });
  }

  static Future<void> setCurrentUserOnline() async {
    await syncCurrentUser(true);
  }

  static Future<void> setCurrentUserOffline() async {
    await syncCurrentUser(false);
  }
}
