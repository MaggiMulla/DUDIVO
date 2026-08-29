import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'session_service.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AuthService {
  static const String authApiBaseUrl = String.fromEnvironment(
    'DUDIVO_AUTH_API_BASE_URL',
    defaultValue: '',
  );


  AuthService._();

  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  bool get isSignedIn => currentUser != null;

  Future<UserCredential> addAccountWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await SessionService.saveCurrentAccount();

    return credential;
  }

  Future<UserCredential> addAccountWithCredential(
    AuthCredential credential,
  ) async {
    final result = await _auth.signInWithCredential(
      credential,
    );

    await SessionService.saveCurrentAccount();

    return result;
  }

  Future<UserCredential> addAccountWithGoogle() async {
    await GoogleSignIn.instance.initialize(
      serverClientId:
          '703709820446-b47fv7cfqnti6qrksugh2u1rnr4kt63d.apps.googleusercontent.com',
    );

    final googleUser =
        await GoogleSignIn.instance.authenticate();

    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google Sign-In did not return an ID token.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    return addAccountWithCredential(credential);
  }

  Future<UserCredential> addAccountWithApple() async {
    final appleCredential =
        await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    final identityToken = appleCredential.identityToken;

    if (identityToken == null || identityToken.isEmpty) {
      throw StateError(
        'Apple Sign-In did not return an identity token.',
      );
    }

    final credential = OAuthProvider('apple.com').credential(
      idToken: identityToken,
      accessToken: appleCredential.authorizationCode,
    );

    return addAccountWithCredential(credential);
  }

  Future<UserCredential> addAccountWithPhoneCredential(
    AuthCredential credential,
  ) async {
    return addAccountWithCredential(credential);
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final credential =
        await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await SessionService.saveCurrentAccount();

    return credential;
  }

  Future<UserCredential> addNewAccountWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await SessionService.saveCurrentAccount();

    return credential;
  }

  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
  }) async {
    final credential =
        await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    await SessionService.saveCurrentAccount();

    return credential;
  }

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken)
        onCodeSent,
    required void Function(FirebaseAuthException error) onVerificationFailed,
    required void Function(PhoneAuthCredential credential)
        onVerificationCompleted,
    required void Function(String verificationId)
        onCodeAutoRetrievalTimeout,
    int? forceResendingToken,
    Duration timeout = const Duration(seconds: 60),
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber.trim(),
      timeout: timeout,
      forceResendingToken: forceResendingToken,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: onCodeAutoRetrievalTimeout,
    );
  }

  Future<UserCredential> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) {
    return _auth.signInWithCredential(credential);
  }

  PhoneAuthCredential phoneCredential({
    required String verificationId,
    required String smsCode,
  }) {
    return PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
  }

  Future<void> signOutGoogle() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Firebase sign-out must still be allowed to complete.
    }
  }

  Future<void> logoutAllDevices() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    if (authApiBaseUrl.trim().isEmpty) {
      throw StateError(
        'Logout all devices is not configured. '
        'Build with --dart-define=DUDIVO_AUTH_API_BASE_URL=<backend-url>.',
      );
    }

    final idToken = await user.getIdToken(true);

    if (idToken == null || idToken.trim().isEmpty) {
      throw StateError(
        'Unable to obtain a Firebase authentication token.',
      );
    }

    final base = authApiBaseUrl.trim().replaceFirst(
      RegExp(r'/+$'),
      '',
    );

    final uri = Uri.parse(
      '$base/auth/logout-all-devices',
    );

    late final http.Response response;

    try {
      response = await http.post(
        uri,
        headers: <String, String>{
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
      );
    } catch (error) {
      throw StateError(
        'Could not contact the authentication server: $error',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Server rejected logout all devices.';

      if (response.body.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);

          if (decoded is Map && decoded['message'] is String) {
            message = decoded['message'] as String;
          }
        } catch (_) {
          // Keep the generic message for non-JSON responses.
        }
      }

      throw StateError(message);
    }

    await signOut();
  }

  Future<void> signOut() async {
    await _auth.signOut();

    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Firebase sign-out remains successful even if
      // Google has no active local session.
    }
  }

  Future<UserCredential> signInWithGoogle() async {
    await GoogleSignIn.instance.initialize(
      serverClientId:
          '703709820446-b47fv7cfqnti6qrksugh2u1rnr4kt63d.apps.googleusercontent.com',
    );

    final googleUser =
        await GoogleSignIn.instance.authenticate();

    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google Sign-In did not return an ID token.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    return _auth.signInWithCredential(credential);
  }

  Future<UserCredential> signInWithApple() async {
    final appleCredential =
        await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    final identityToken = appleCredential.identityToken;

    if (identityToken == null || identityToken.isEmpty) {
      throw StateError(
        'Apple Sign-In did not return an identity token.',
      );
    }

    final credential = OAuthProvider('apple.com').credential(
      idToken: identityToken,
      accessToken: appleCredential.authorizationCode,
    );

    return _auth.signInWithCredential(credential);
  }

  List<String> get linkedProviders {
    final user = currentUser;

    if (user == null) {
      return const <String>[];
    }

    return user.providerData
        .map((provider) => provider.providerId)
        .where((providerId) => providerId.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  bool hasLinkedProvider(String providerId) {
    return linkedProviders.contains(providerId);
  }

  bool get hasEmailProvider {
    return hasLinkedProvider(
      EmailAuthProvider.PROVIDER_ID,
    );
  }

  bool get hasGoogleProvider {
    return hasLinkedProvider(
      GoogleAuthProvider.PROVIDER_ID,
    );
  }

  bool get hasAppleProvider {
    return hasLinkedProvider(
      'apple.com',
    );
  }

  bool get hasPhoneProvider {
    return hasLinkedProvider(
      PhoneAuthProvider.PROVIDER_ID,
    );
  }

  Future<UserCredential> linkGoogle() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    await GoogleSignIn.instance.initialize(
      serverClientId:
          '703709820446-b47fv7cfqnti6qrksugh2u1rnr4kt63d.apps.googleusercontent.com',
    );

    final googleUser =
        await GoogleSignIn.instance.authenticate();

    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google Sign-In did not return an ID token.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    return user.linkWithCredential(credential);
  }

  Future<UserCredential> linkApple() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final appleCredential =
        await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    final identityToken = appleCredential.identityToken;

    if (identityToken == null || identityToken.isEmpty) {
      throw StateError(
        'Apple Sign-In did not return an identity token.',
      );
    }

    final credential = OAuthProvider('apple.com').credential(
      idToken: identityToken,
      accessToken: appleCredential.authorizationCode,
    );

    return user.linkWithCredential(credential);
  }

  Future<UserCredential> linkPhone({
    required String verificationId,
    required String smsCode,
  }) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );

    return user.linkWithCredential(credential);
  }

  Future<void> startPhoneLinkVerification({
    required String phoneNumber,
    required void Function(String verificationId)
        onCodeSent,
    required void Function(FirebaseAuthException error)
        onVerificationFailed,
    void Function(PhoneAuthCredential credential)?
        onVerificationCompleted,
    void Function(String verificationId)?
        onCodeAutoRetrievalTimeout,
  }) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber.trim(),
      verificationCompleted:
          onVerificationCompleted ?? (_) {},
      verificationFailed: onVerificationFailed,
      codeSent: (
        String verificationId,
        int? forceResendingToken,
      ) {
        onCodeSent(verificationId);
      },
      codeAutoRetrievalTimeout:
          onCodeAutoRetrievalTimeout ?? (_) {},
    );
  }

  Future<UserCredential> linkCredential(
    AuthCredential credential,
  ) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    return user.linkWithCredential(credential);
  }

  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    return user.reauthenticateWithCredential(credential);
  }


  Future<void> unlinkProvider(String providerId) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final providers = linkedProviders;

    if (!providers.contains(providerId)) {
      return;
    }

    if (providers.length <= 1) {
      throw StateError(
        'Cannot remove the only sign-in method on the account.',
      );
    }

    await user.unlink(providerId);
  }

  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  bool get isEmailVerified {
    return currentUser?.emailVerified ?? false;
  }

  bool get canUseEmailRecovery {
    final user = currentUser;

    if (user == null) {
      return false;
    }

    return user.email != null &&
        user.email!.trim().isNotEmpty &&
        hasEmailProvider;
  }

  Future<void> sendEmailVerification() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    if (user.email == null || user.email!.trim().isEmpty) {
      throw StateError(
        'This account does not have an email address.',
      );
    }

    if (user.emailVerified) {
      return;
    }

    await user.sendEmailVerification();
  }

  Future<bool> refreshEmailVerificationStatus() async {
    final user = currentUser;

    if (user == null) {
      return false;
    }

    await user.reload();

    final refreshedUser = _auth.currentUser;

    return refreshedUser?.emailVerified ?? false;
  }

  Future<void> recoverPassword(String email) async {
    final value = email.trim();

    if (value.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-email',
        message: 'Enter your email address.',
      );
    }

    await sendPasswordReset(value);
  }

  Future<void> updateDisplayName(String name) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    await user.updateDisplayName(name.trim());
    await user.reload();
  }

  Future<UserCredential> reauthenticateWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );

    return user.reauthenticateWithCredential(
      credential,
    );
  }

  Future<UserCredential> reauthenticateWithGoogle() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    await GoogleSignIn.instance.initialize(
      serverClientId:
          '703709820446-b47fv7cfqnti6qrksugh2u1rnr4kt63d.apps.googleusercontent.com',
    );

    final googleUser =
        await GoogleSignIn.instance.authenticate();

    final googleAuth = googleUser.authentication;
    final idToken = googleAuth.idToken;

    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'Google Sign-In did not return an ID token.',
      );
    }

    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
    );

    return user.reauthenticateWithCredential(
      credential,
    );
  }

  Future<UserCredential> reauthenticateWithApple() async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final appleCredential =
        await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName,
      ],
    );

    final identityToken = appleCredential.identityToken;

    if (identityToken == null || identityToken.isEmpty) {
      throw StateError(
        'Apple Sign-In did not return an identity token.',
      );
    }

    final credential = OAuthProvider('apple.com').credential(
      idToken: identityToken,
      accessToken: appleCredential.authorizationCode,
    );

    return user.reauthenticateWithCredential(
      credential,
    );
  }

  Future<UserCredential> reauthenticateWithPhoneCredential(
    AuthCredential credential,
  ) async {
    final user = currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    return user.reauthenticateWithCredential(
      credential,
    );
  }

  Future<UserCredential> reauthenticateWithPhone({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );

    return reauthenticateWithPhoneCredential(
      credential,
    );
  }

  Future<UserCredential> reauthenticateWithLinkedProvider(
    String providerId, {
    String? email,
    String? password,
  }) async {
    switch (providerId) {
      case 'password':
        if (email == null || password == null) {
          throw ArgumentError(
            'Email and password are required for email re-authentication.',
          );
        }

        return reauthenticateWithEmailPassword(
          email: email,
          password: password,
        );

      case 'google.com':
        return reauthenticateWithGoogle();

      case 'apple.com':
        return reauthenticateWithApple();

      default:
        throw UnsupportedError(
          'Re-authentication is not implemented for provider: $providerId',
        );
    }
  }

  bool get requiresRecentLogin {
    final user = currentUser;

    if (user == null) {
      return false;
    }

    return user.metadata.lastSignInTime != null;
  }

  bool isSensitiveAuthError(FirebaseAuthException error) {
    return error.code == 'requires-recent-login';
  }

    /// Permanently deletes the currently signed-in Firebase account.
    ///
    /// Firebase requires recent authentication for this sensitive
    /// operation. If the user's session is too old, Firebase throws
    /// `requires-recent-login`; the caller can then use one of the
    /// existing reauthentication methods before trying again.
    Future<void> deleteAccount() async {
      final user = currentUser;

      if (user == null) {
        throw StateError('No signed-in user.');
      }

      try {
        await user.delete();
      } on FirebaseAuthException catch (error) {
        if (error.code == 'requires-recent-login') {
          rethrow;
        }

        throw StateError(
          authenticationMethodErrorMessage(error),
        );
      }
    }


  // ==========================================================
  // POINT 5 — CHANGE AUTHENTICATION METHOD
  // ==========================================================

  /// The currently authenticated Firebase user.
  User? get authenticatedUser => _auth.currentUser;

  /// Firebase UID of the currently authenticated user.
  String? get authenticatedUserId => _auth.currentUser?.uid;

  /// Authentication providers currently linked to this account.
  ///
  /// Examples:
  ///   password
  ///   phone
  ///   google.com
  ///   apple.com
  List<String> get linkedProviderIds {
    final user = _auth.currentUser;

    if (user == null) {
      return const <String>[];
    }

    return user.providerData
        .map((info) => info.providerId)
        .where((id) => id.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  /// Whether a particular provider is linked.

  /// Whether the account has at least one usable sign-in method.
  bool get hasUsableAuthenticationMethod {
    return linkedProviderIds.isNotEmpty;
  }

  /// Re-authenticate the current Firebase account.
  ///
  /// The caller supplies the credential obtained from the provider.
  /// This keeps Google, Apple, phone and password reauthentication
  /// centralized while allowing the UI to obtain provider credentials
  /// using the appropriate SDK.
  Future<UserCredential> reauthenticate(
    AuthCredential credential,
  ) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    return user.reauthenticateWithCredential(credential);
  }

  /// Re-authenticate using the current email/password credentials.
  Future<UserCredential> reauthenticateWithEmail({
    required String email,
    required String password,
  }) async {
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );

    return reauthenticate(credential);
  }

  /// Link an arbitrary Firebase credential to the CURRENT account.
  ///
  /// This is the central method used by Google, Apple, phone and
  /// other Firebase authentication providers.
  ///
  /// IMPORTANT:
  /// linkWithCredential() preserves the existing Firebase UID.
  /// It does NOT create another Firebase account.
  Future<UserCredential> linkAuthenticationCredential(
    AuthCredential credential,
  ) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final result = await user.linkWithCredential(credential);
    await user.reload();

    return result;
  }

  /// Link an email/password authentication method to the current
  /// Firebase account while preserving the existing Firebase UID.
  Future<UserCredential> linkEmailPassword({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim();

    if (normalizedEmail.isEmpty) {
      throw ArgumentError('Email cannot be empty.');
    }

    if (password.length < 6) {
      throw ArgumentError(
        'Password must contain at least 6 characters.',
      );
    }

    final credential = EmailAuthProvider.credential(
      email: normalizedEmail,
      password: password,
    );

    return linkAuthenticationCredential(credential);
  }


    

/// Change the password of the existing email/password provider.
  ///
  /// Firebase may require recent authentication. In that case the
  /// caller should catch FirebaseAuthException with
  /// requires-recent-login and call reauthenticateWithEmail().
  Future<void> changePassword(String newPassword) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    if (newPassword.length < 6) {
      throw ArgumentError(
        'Password must contain at least 6 characters.',
      );
    }

    if (!hasLinkedProvider('password')) {
      throw StateError(
        'This account does not have an email/password '
        'authentication method.',
      );
    }

    await user.updatePassword(newPassword);
    await user.reload();
  }

  /// Update the email address of the existing Firebase account.
  ///
  /// This does NOT create another Firebase user.
  Future<void> changeEmail(String newEmail) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final email = newEmail.trim();

    if (email.isEmpty) {
      throw ArgumentError('Email cannot be empty.');
    }

    await user.verifyBeforeUpdateEmail(email);
    await user.reload();
  }

  /// Unlink an authentication provider from the existing account.
  ///
  /// The operation is rejected when it would leave the account
  /// without any authentication method.
  Future<User> unlinkAuthenticationProvider(
    String providerId,
  ) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final provider = providerId.trim();

    if (provider.isEmpty) {
      throw ArgumentError('Provider ID cannot be empty.');
    }

    final providers = linkedProviderIds;

    if (!providers.contains(provider)) {
      throw StateError(
        'Authentication provider "$provider" is not linked.',
      );
    }

    if (providers.length <= 1) {
      throw StateError(
        'You cannot remove the last authentication method '
        'from your DUDIVO account.',
      );
    }

    final updatedUser = await user.unlink(provider);
    await updatedUser.reload();

    return updatedUser;
  }

  /// Convenience method for unlinking Google.
  Future<User> unlinkGoogle() {
    return unlinkAuthenticationProvider('google.com');
  }

  /// Convenience method for unlinking Apple.
  Future<User> unlinkApple() {
    return unlinkAuthenticationProvider('apple.com');
  }

  /// Convenience method for unlinking phone authentication.
  Future<User> unlinkPhone() {
    return unlinkAuthenticationProvider('phone');
  }

  /// Convenience method for unlinking email/password.

  /// Returns true when Firebase requires recent authentication.
  bool isRecentLoginRequired(FirebaseAuthException error) {
    return error.code == 'requires-recent-login';
  }

  /// Converts provider/linking errors into user-friendly messages.
  String authenticationMethodErrorMessage(
    FirebaseAuthException error,
  ) {
    switch (error.code) {
      case 'provider-already-linked':
        return 'This authentication method is already linked to your DUDIVO account.';

      case 'credential-already-in-use':
        return 'That authentication method is already connected to another account.';

      case 'email-already-in-use':
        return 'That email address is already connected to another account.';

      case 'requires-recent-login':
        return 'Please sign in again before changing your authentication method.';

      case 'operation-not-allowed':
        return 'This authentication method is not currently available.';

      case 'invalid-credential':
        return 'The authentication credential is invalid or has expired.';

      case 'invalid-email':
        return 'That email address is not valid.';

      case 'weak-password':
        return 'Choose a stronger password.';

      case 'user-disabled':
        return 'This DUDIVO account has been disabled.';

      case 'network-request-failed':
        return 'Network connection failed. Try again.';

      default:
        return error.message ??
            'Could not change the authentication method.';
    }
  }

  /// Performs an authentication-method change operation while
  /// preserving the existing Firebase UID.
  ///
  /// The callback must return an AuthCredential obtained from the
  /// provider SDK. This allows Google, Apple and phone to share the
  /// same safe linking path.
  Future<UserCredential> changeAuthenticationMethod({
    required Future<AuthCredential> Function() credentialBuilder,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final credential = await credentialBuilder();

    return linkAuthenticationCredential(credential);
  }

  /// Reloads the Firebase user and returns the refreshed provider list.
  Future<List<String>> refreshAuthenticationMethods() async {
    final user = _auth.currentUser;

    if (user == null) {
      return const <String>[];
    }

    await user.reload();

    return linkedProviderIds;
  }

  /// Re-authenticate and then perform a sensitive account operation.
  ///
  /// Useful for password/email changes and other Firebase operations
  /// protected by recent-login requirements.
  Future<T> withReauthentication<T>({
    required AuthCredential credential,
    required Future<T> Function() operation,
  }) async {
    await reauthenticate(credential);
    return operation();
  }

}
