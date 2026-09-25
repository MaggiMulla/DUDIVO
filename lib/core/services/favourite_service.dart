import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class FavouriteService {
  FavouriteService._();

  static final FirebaseDatabase _database =
      FirebaseDatabase.instance;

  static DatabaseReference _favouritesRef(String userId) {
    return _database.ref('favourites/$userId');
  }

  static DatabaseReference _favOfRef(String userId) {
    return _database.ref('favOf/$userId');
  }

  static Future<bool> isFavourite(
    String ownerId,
    String targetId,
  ) async {
    final owner = ownerId.trim();
    final target = targetId.trim();

    if (owner.isEmpty || target.isEmpty || owner == target) {
      return false;
    }

    try {
      final snapshot =
          await _favouritesRef(owner).child(target).get();
      return snapshot.value == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isFavOf(
    String ownerId,
    String targetId,
  ) async {
    final owner = ownerId.trim();
    final target = targetId.trim();

    if (owner.isEmpty || target.isEmpty || owner == target) {
      return false;
    }

    try {
      final snapshot =
          await _favOfRef(owner).child(target).get();
      return snapshot.value == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isCurrentUserFavouriteOf(
    String targetId,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    return isFavourite(user.uid, targetId);
  }

  static Future<bool> isCurrentUserFavOf(
    String targetId,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    return isFavOf(user.uid, targetId);
  }

  static Future<void> setFavourite(
    String targetUserId,
    bool value,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final owner = user.uid.trim();
    final target = targetUserId.trim();

    if (owner.isEmpty || target.isEmpty || owner == target) {
      return;
    }

    await _database.ref().update({
      'favourites/$owner/$target': value ? true : null,
      'favOf/$target/$owner': value ? true : null,
    });
  }

  static Future<bool> toggle(String targetUserId) async {
    final current =
        await isCurrentUserFavouriteOf(targetUserId);

    await setFavourite(targetUserId, !current);

    return !current;
  }

  static Future<List<String>> allFavouritesFor(
    String userId,
  ) async {
    final id = userId.trim();
    if (id.isEmpty) return const <String>[];

    try {
      final snapshot = await _favouritesRef(id).get();
      final result = <String>[];

      if (snapshot.value is Map) {
        final raw =
            Map<Object?, Object?>.from(snapshot.value as Map);

        for (final entry in raw.entries) {
          if (entry.value == true && entry.key != null) {
            result.add(entry.key.toString());
          }
        }
      }

      result.sort();
      return List.unmodifiable(result);
    } catch (_) {
      return const <String>[];
    }
  }

  static Future<List<String>> allFavOfFor(
    String userId,
  ) async {
    final id = userId.trim();
    if (id.isEmpty) return const <String>[];

    try {
      final snapshot = await _favOfRef(id).get();
      final result = <String>[];

      if (snapshot.value is Map) {
        final raw =
            Map<Object?, Object?>.from(snapshot.value as Map);

        for (final entry in raw.entries) {
          if (entry.value == true && entry.key != null) {
            result.add(entry.key.toString());
          }
        }
      }

      result.sort();
      return List.unmodifiable(result);
    } catch (_) {
      return const <String>[];
    }
  }
}
