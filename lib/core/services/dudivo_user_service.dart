import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_profile.dart';
import 'profile_service.dart';

class DudivoUserService {
  DudivoUserService._();

  static final DudivoUserService instance =
      DudivoUserService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ProfileService _profiles =
      ProfileService.instance;

  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<UserProfile?> currentProfile() async {
    final user = currentUser;

    if (user == null) {
      return null;
    }

    return _profiles.ensureProfile(
      displayName: user.displayName,
    );
  }

  Future<void> createProfileAfterRegistration({
    required String displayName,
  }) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    await _profiles.saveProfile(
      UserProfile(
        id: user.uid,
        displayName: displayName.trim(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        availableForCalls: true,
      ),
    );
  }

  Future<void> signOut() {
    return _auth.signOut();
  }
}
