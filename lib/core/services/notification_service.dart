import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class NotificationService {
  static final List<String> _notifications =
      <String>[];

  static final FirebaseDatabase _database =
      FirebaseDatabase.instance;

  static void add(String value) {
    final text = value.trim();

    if (text.isEmpty) {
      return;
    }

    _notifications.insert(0, text);

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final ref =
        _database.ref('notifications/${user.uid}').push();

    ref.set(<String, Object?>{
      'text': text,
      'createdAt': ServerValue.timestamp,
      'read': false,
    }).catchError((_) {});
  }

  static List<String> get notifications =>
      List.unmodifiable(_notifications);

  static void clear() {
    _notifications.clear();
  }

  static Future<void> initializeCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final snapshot =
        await _database
            .ref('notifications/${user.uid}')
            .get();

    _notifications.clear();

    if (snapshot.value is! Map) {
      return;
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final values = <MapEntry<int, String>>[];

    for (final entry in raw.entries) {
      if (entry.value is! Map) {
        continue;
      }

      final map = Map<Object?, Object?>.from(
        entry.value as Map,
      );

      final text = map['text']?.toString().trim();

      if (text == null || text.isEmpty) {
        continue;
      }

      final timestamp =
          int.tryParse(
                map['createdAt']?.toString() ?? '',
              ) ??
              0;

      values.add(
        MapEntry(timestamp, text),
      );
    }

    values.sort(
      (a, b) => b.key.compareTo(a.key),
    );

    _notifications.addAll(
      values.map((entry) => entry.value),
    );
  }
}
