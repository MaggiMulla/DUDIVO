import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local account-scoped coin wallet.
///
/// Coins are persisted separately for each Firebase account so signing out
/// and signing into another account cannot reuse the previous account's
/// local balance.
///
/// IMPORTANT:
/// This is a client-side wallet foundation. Production purchases must still
/// be granted by trusted backend/billing verification rather than trusting
/// a client-generated balance.
class CoinService {
  static const String _keyPrefix = 'dudivo_coins_v2_';

  static int _balance = 0;
  static String? _loadedUserId;
  static bool _loading = false;

  static int get balance => _balance;

  static String? get loadedUserId => _loadedUserId;

  static String _keyFor(String userId) {
    return '$_keyPrefix$userId';
  }

  /// Loads the wallet belonging to the currently authenticated Firebase user.
  ///
  /// Safe to call repeatedly.
  static Future<void> initializeCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _balance = 0;
      _loadedUserId = null;
      return;
    }

    final uid = user.uid.trim();

    if (uid.isEmpty) {
      _balance = 0;
      _loadedUserId = null;
      return;
    }

    if (_loadedUserId == uid && !_loading) {
      return;
    }

    _loading = true;

    try {
      final preferences = await SharedPreferences.getInstance();

      _balance = preferences.getInt(_keyFor(uid)) ?? 0;
      if (_balance < 0) {
        _balance = 0;
      }

      _loadedUserId = uid;
    } catch (_) {
      // Keep the current in-memory value if local storage is unavailable.
    } finally {
      _loading = false;
    }
  }

  static void add(int amount) {
    if (amount <= 0) {
      return;
    }

    _balance += amount;
    _persist();
  }

  static bool spend(int amount) {
    if (amount <= 0 || _balance < amount) {
      return false;
    }

    _balance -= amount;
    _persist();

    return true;
  }

  static void setBalance(int amount) {
    _balance = amount < 0 ? 0 : amount;
    _persist();
  }

  /// Clears only the in-memory wallet when the current account changes.
  ///
  /// The persisted wallet remains associated with its Firebase UID and will
  /// be restored if that account signs in again.
  static void resetSession() {
    _balance = 0;
    _loadedUserId = null;
  }

  static Future<void> _persist() async {
    final uid = _loadedUserId ?? FirebaseAuth.instance.currentUser?.uid.trim();

    if (uid == null || uid.isEmpty) {
      return;
    }

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setInt(_keyFor(uid), _balance);
    } catch (_) {
      // Wallet persistence is best-effort at this layer.
    }
  }
}
