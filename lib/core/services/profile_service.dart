import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/user_profile.dart';
import 'public_link_service.dart';

class ProfileService {
  ProfileService._();

  static final ProfileService instance = ProfileService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DatabaseReference get _usersRef => _database.ref('users');

  String? get currentUserId => _auth.currentUser?.uid;

  DatabaseReference userRef(String userId) {
    return _usersRef.child(userId);
  }

  Stream<UserProfile?> watchProfile(String userId) {
    final ownerId = currentUserId;

    if (ownerId == null || ownerId != userId) {
      return Stream<UserProfile?>.fromFuture(getProfile(userId));
    }

    return userRef(userId).onValue.map((event) {
      final value = event.snapshot.value;
      if (value is! Map) return null;

      return UserProfile.fromMap(userId, Map<dynamic, dynamic>.from(value));
    });
  }

  Future<UserProfile?> getProfile(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) return null;

    if (currentUserId == id) {
      final snapshot = await userRef(id).get();
      final value = snapshot.value;

      if (value is! Map) return null;

      return UserProfile.fromMap(id, Map<dynamic, dynamic>.from(value));
    }

    return PublicLinkService.instance.getProfileByUserId(id);
  }

  Future<UserProfile> ensureProfile({String? displayName}) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final existing = await getProfile(user.uid);

    if (existing != null) {
      final fallback = displayName?.trim().isNotEmpty == true
          ? displayName!.trim()
          : (user.displayName?.trim() ?? '');
      final existingName = existing.displayName.trim();
      final generic =
          existingName.isEmpty ||
          existingName.toLowerCase() == 'user' ||
          existingName.toLowerCase() == 'dudivo user';

      if (generic && fallback.isNotEmpty) {
        final repaired = existing.copyWith(displayName: fallback);
        await saveProfile(repaired);
        return repaired;
      }

      return existing;
    }

    final now = DateTime.now();

    final profile = UserProfile(
      id: user.uid,
      displayName: displayName?.trim().isNotEmpty == true
          ? displayName!.trim()
          : (user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : 'DUDIVO User'),
      createdAt: now,
      updatedAt: now,
      availableForCalls: true,
    );

    final initialData = profile.toMap();
    initialData.remove('id');
    initialData.remove('premium');
    initialData.remove('founder');
    initialData.remove('rating');
    initialData.remove('badges');
    initialData.remove('echoCount');

    await userRef(user.uid).update(initialData);

    return profile;
  }

  Future<void> saveProfile(UserProfile profile) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    if (user.uid != profile.id) {
      throw StateError('Profile does not belong to signed-in user.');
    }

    final updated = profile.copyWith(updatedAt: DateTime.now());

    final profileData = updated.toMap();
    profileData.remove('id');
    profileData.remove('createdAt');
    profileData.remove('premium');
    profileData.remove('founder');
    profileData.remove('rating');
    profileData.remove('badges');
    profileData.remove('echoCount');

    await userRef(profile.id).update(profileData);

    if (user.displayName != updated.displayName) {
      await user.updateDisplayName(updated.displayName);
    }
  }

  Future<void> setOnline(String userId, bool online) async {
    await userRef(userId).update({
      'online': online,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> setAvailableForCalls(String userId, bool available) async {
    await userRef(userId).update({
      'availableForCalls': available,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }
}
