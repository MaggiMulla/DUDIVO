import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import 'storage_service.dart';

class SavedAccount {
  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final DateTime lastUsedAt;

  const SavedAccount({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    required this.lastUsedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'lastUsedAt': lastUsedAt.toIso8601String(),
    };
  }

  factory SavedAccount.fromMap(Map<String, dynamic> map) {
    return SavedAccount(
      uid: map['uid']?.toString() ?? '',
      email: map['email']?.toString(),
      displayName: map['displayName']?.toString(),
      photoUrl: map['photoUrl']?.toString(),
      lastUsedAt: DateTime.tryParse(
            map['lastUsedAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}


class RateLimitResult {
  final bool allowed;
  final int remaining;
  final DateTime? retryAt;

  const RateLimitResult({
    required this.allowed,
    required this.remaining,
    this.retryAt,
  });

  Duration? get retryAfter {
    final value = retryAt;

    if (value == null) {
      return null;
    }

    final duration = value.difference(DateTime.now().toUtc());

    if (duration.isNegative) {
      return Duration.zero;
    }

    return duration;
  }
}

class _RateLimitBucket {
  final List<DateTime> attempts = <DateTime>[];
}


enum MfaReadiness {
  unavailable,
  ready,
  enrolled,
}

class SessionService {
  // ==========================================================
  // POINT 4 — RATE LIMITING
  // ==========================================================

  /// Maximum number of identical operations allowed locally
  /// during the configured window.
  ///
  /// This is only a client-side protection against accidental
  /// request storms. Server-side rate limiting remains the
  /// authoritative security boundary.
  static const int rateLimitMaxAttempts = 5;

  static const Duration rateLimitWindow =
      Duration(minutes: 1);

  static final Map<String, _RateLimitBucket>
      _rateLimitBuckets = <String, _RateLimitBucket>{};


  SessionService._();

  static final SessionService instance = SessionService._();

  static const key = 'session_active';
  static const savedAccountsKey = 'saved_accounts';

  static const mfaEnabledKey = 'mfa_enabled';
  static const deviceIdKey = 'dudivo_device_id';
  static const deviceSessionKey = 'device_session_id';
  static const suspiciousLoginKey = 'suspicious_login';
  static final storage = StorageService.instance;

  static bool get isLoggedIn {
    return storage.read(key) == true;
  }

  static Future<void> login() async {
    await storage.write(key, true);
  }

  static Future<void> logout() async {
    await storage.delete(key);
  }

  static List<SavedAccount> get savedAccounts {
    final raw = storage.read(savedAccountsKey);

    if (raw is! List) {
      return const <SavedAccount>[];
    }

    return raw
        .whereType<String>()
        .map((value) {
          try {
            final decoded = jsonDecode(value);

            if (decoded is Map) {
              return SavedAccount.fromMap(
                Map<String, dynamic>.from(decoded),
              );
            }
          } catch (_) {}

          return null;
        })
        .whereType<SavedAccount>()
        .where((account) => account.uid.isNotEmpty)
        .toList();
  }

  static SavedAccount? get currentSavedAccount {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      return null;
    }

    for (final account in savedAccounts) {
      if (account.uid == uid) {
        return account;
      }
    }

    return null;
  }

  static bool hasSavedAccount(String uid) {
    return savedAccounts.any(
      (account) => account.uid == uid,
    );
  }

  static Future<void> addAccount(User user) async {
    if (user.uid.trim().isEmpty) {
      throw ArgumentError('Account UID cannot be empty.');
    }

    final account = SavedAccount(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      photoUrl: user.photoURL,
      lastUsedAt: DateTime.now(),
    );

    final accounts = savedAccounts
        .where((item) => item.uid != user.uid)
        .toList();

    accounts.insert(0, account);

    await _saveAccounts(accounts);
  }

  static Future<void> saveCurrentAccount() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    await addAccount(user);
  }

  static Future<void> touchCurrentAccount() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    await saveCurrentAccount();
  }

  static Future<void> removeSavedAccount(String uid) async {
    final accounts = savedAccounts
        .where((account) => account.uid != uid)
        .toList();

    await _saveAccounts(accounts);
  }

  static Future<void> clearSavedAccounts() async {
    await storage.delete(savedAccountsKey);
  }

  /// Synchronizes local DUDIVO session metadata with Firebase Auth.
  ///
  /// FirebaseAuth remains the source of truth for authentication.
  /// Local storage only keeps DUDIVO session/account metadata.
  static Future<void> synchronize() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      await logout();
      return;
    }

    await login();
    await saveCurrentAccount();
  }


  /// Persistent identifier for this app installation.
  ///
  /// This is NOT the Firebase UID.
  /// Firebase Auth remains the authoritative user identity.
  static Future<String> getDeviceId() async {
    final existing = storage.read(deviceIdKey);

    if (existing is String && existing.trim().isNotEmpty) {
      return existing.trim();
    }

    const alphabet =
        'abcdefghijklmnopqrstuvwxyz'
        'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
        '0123456789';

    final random = Random.secure();

    final deviceId = List<String>.generate(
      32,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();

    await storage.write(deviceIdKey, deviceId);

    return deviceId;
  }

  /// Creates or refreshes the server-side session record
  /// for the currently authenticated Firebase user/device.
  static Future<void> registerDeviceSession() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final deviceId = await getDeviceId();
    final now = DateTime.now().toUtc().toIso8601String();

    final ref = FirebaseDatabase.instance
        .ref('users/${user.uid}/sessions/$deviceId');

    final existing = await ref.get();

    final data = <String, Object?>{
      'uid': user.uid,
      'deviceId': deviceId,
      'lastActiveAt': now,
    };

    if (!existing.exists) {
      data['createdAt'] = now;
    }

    await ref.update(data);

    await storage.write(
      deviceSessionKey,
      deviceId,
    );
  }

  /// Updates the current server-side session activity timestamp.
  static Future<void> touchDeviceSession() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final deviceId = await getDeviceId();
    final now = DateTime.now().toUtc().toIso8601String();

    await FirebaseDatabase.instance
        .ref('users/${user.uid}/sessions/$deviceId')
        .update(<String, Object?>{
      'uid': user.uid,
      'deviceId': deviceId,
      'lastActiveAt': now,
    });
  }

  /// Removes this device's server-side session record.
  static Future<void> unregisterDeviceSession() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final deviceId = await getDeviceId();

    await FirebaseDatabase.instance
        .ref('users/${user.uid}/sessions/$deviceId')
        .remove();

    await storage.delete(deviceSessionKey);
  }


  /// Performs a lightweight client-side suspicious-login check.
  ///
  /// This does NOT replace server-side security enforcement.
  /// The server remains authoritative for risk decisions.
  static Future<bool> detectSuspiciousLogin() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return false;
    }

    final deviceId = await getDeviceId();
    final existingAccount = currentSavedAccount;

    final isKnownDevice = existingAccount != null &&
        hasSavedAccount(user.uid);

    final suspicious = !isKnownDevice;

    await storage.write(
      suspiciousLoginKey,
      suspicious,
    );

    await _recordLoginSecurityEvent(
      user: user,
      deviceId: deviceId,
      suspicious: suspicious,
    );

    return suspicious;
  }

  /// Whether the most recent login was flagged as suspicious.
  static bool get wasLastLoginSuspicious {
    return storage.read(suspiciousLoginKey) == true;
  }

  /// Clears the local suspicious-login flag after the event
  /// has been reviewed or acknowledged.
  static Future<void> clearSuspiciousLoginFlag() async {
    await storage.delete(suspiciousLoginKey);
  }

  /// Records a security event for later server-side analysis.
  ///
  /// This record is informational only. Firebase security rules
  /// remain responsible for protecting the data.
  static Future<void> _recordLoginSecurityEvent({
    required User user,
    required String deviceId,
    required bool suspicious,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();

    final ref = FirebaseDatabase.instance
        .ref('users/${user.uid}/security_events')
        .push();

    await ref.set(<String, Object?>{
      'uid': user.uid,
      'deviceId': deviceId,
      'event': 'login',
      'suspicious': suspicious,
      'providerIds': user.providerData
          .map((provider) => provider.providerId)
          .toList(growable: false),
      'createdAt': now,
    });
  }


  /// Checks whether an operation is currently allowed.
  ///
  /// Example operation names:
  ///   login
  ///   otp_request
  ///   password_reset
  ///   account_switch
  ///   sensitive_auth
  static RateLimitResult checkRateLimit(
    String operation,
  ) {
    final normalized = operation.trim().toLowerCase();

    if (normalized.isEmpty) {
      throw ArgumentError(
        'Rate-limit operation cannot be empty.',
      );
    }

    final now = DateTime.now().toUtc();

    final bucket = _rateLimitBuckets.putIfAbsent(
      normalized,
      _RateLimitBucket.new,
    );

    bucket.attempts.removeWhere(
      (time) => now.difference(time) >= rateLimitWindow,
    );

    if (bucket.attempts.length >= rateLimitMaxAttempts) {
      final retryAt = bucket.attempts.first.add(
        rateLimitWindow,
      );

      return RateLimitResult(
        allowed: false,
        remaining: 0,
        retryAt: retryAt,
      );
    }

    return RateLimitResult(
      allowed: true,
      remaining: rateLimitMaxAttempts -
          bucket.attempts.length,
    );
  }

  /// Records one attempt for an operation.
  ///
  /// The caller should check the returned result before
  /// performing the actual request.
  static RateLimitResult consumeRateLimit(
    String operation,
  ) {
    final result = checkRateLimit(operation);

    if (!result.allowed) {
      return result;
    }

    final normalized = operation.trim().toLowerCase();

    final bucket = _rateLimitBuckets.putIfAbsent(
      normalized,
      _RateLimitBucket.new,
    );

    bucket.attempts.add(
      DateTime.now().toUtc(),
    );

    return RateLimitResult(
      allowed: true,
      remaining: rateLimitMaxAttempts -
          bucket.attempts.length,
    );
  }

  /// Removes the local rate-limit state for one operation.
  static void clearRateLimit(String operation) {
    final normalized = operation.trim().toLowerCase();

    if (normalized.isEmpty) {
      return;
    }

    _rateLimitBuckets.remove(normalized);
  }

  /// Removes all local rate-limit state.
  static void clearAllRateLimits() {
    _rateLimitBuckets.clear();
  }


  // ==========================================================
  // POINT 5 — MFA-READY ARCHITECTURE
  // ==========================================================

  /// Returns the current MFA readiness state.
  ///
  /// This does not perform MFA itself. It provides a stable
  /// abstraction so enrollment/challenge flows can be added
  /// later without changing the rest of the authentication
  /// architecture.
  static MfaReadiness get mfaReadiness {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return MfaReadiness.unavailable;
    }

    final enrolled = storage.read(mfaEnabledKey) == true;

    if (enrolled) {
      return MfaReadiness.enrolled;
    }

    return MfaReadiness.ready;
  }

  /// Whether the current account has MFA marked as enrolled.
  static bool get isMfaEnrolled {
    return storage.read(mfaEnabledKey) == true;
  }

  /// Marks MFA as enrolled locally.
  ///
  /// The actual MFA enrollment must eventually be confirmed by
  /// the backend/Firebase authentication layer. This local flag
  /// is only an architectural placeholder and must not be used
  /// as a security decision.
  static Future<void> markMfaEnrolled() async {
    await storage.write(
      mfaEnabledKey,
      true,
    );
  }

  /// Clears the local MFA enrollment marker.
  ///
  /// This is intended for account/session cleanup only.
  static Future<void> clearMfaEnrollment() async {
    await storage.delete(mfaEnabledKey);
  }

  /// Returns the authentication providers currently available
  /// for the signed-in Firebase account.
  static List<String> get mfaReadyProviders {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <String>[];
    }

    return user.providerData
        .map((provider) => provider.providerId)
        .where((providerId) => providerId.trim().isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  /// Returns whether the current account has at least one
  /// authentication method suitable for a future MFA flow.
  static bool get hasMfaReadyAuthenticationMethod {
    final providers = mfaReadyProviders;

    return providers.contains('password') ||
        providers.contains('google.com') ||
        providers.contains('apple.com') ||
        providers.contains('phone');
  }

  static Future<void> _saveAccounts(
    List<SavedAccount> accounts,
  ) async {
    await storage.write(
      savedAccountsKey,
      accounts
          .map((account) => jsonEncode(account.toMap()))
          .toList(),
    );
  }
}
