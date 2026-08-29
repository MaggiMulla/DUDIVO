import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// Phase E — Point 3
///
/// Server-side enforcement client.
///
/// IMPORTANT:
/// The Flutter application does NOT decide whether an account should be
/// banned, suspended, or permanently restricted. It only reads enforcement
/// state produced by the trusted backend.
///
/// The backend must validate:
///   - Firebase UID
///   - moderator/admin authorization
///   - risk evidence
///   - connected-account evidence
///   - false-positive safeguards
///   - audit requirements
///   - enforcement duration
///
/// Client-side risk scores are never sufficient for enforcement.
class ServerEnforcementService {
  ServerEnforcementService._();

  static final ServerEnforcementService instance =
      ServerEnforcementService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  static const String _enforcementPath = 'account_enforcement';

  /// Returns the current server-authoritative enforcement state.
  Future<ServerEnforcementState?> getCurrentEnforcement() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    final snapshot = await _database
        .ref('$_enforcementPath/${user.uid}')
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return null;
    }

    final raw = Map<dynamic, dynamic>.from(
      snapshot.value as Map,
    );

    return ServerEnforcementState.fromMap(
      Map<String, dynamic>.from(raw),
    );
  }

  /// Checks whether the current account is server-restricted.
  ///
  /// This method only reads backend state. It never creates or modifies
  /// enforcement records.
  Future<bool> isCurrentUserRestricted() async {
    final state = await getCurrentEnforcement();

    if (state == null) {
      return false;
    }

    return state.isCurrentlyEnforced;
  }

  /// Returns the server's enforcement action, if any.
  Future<EnforcementAction> getCurrentAction() async {
    final state = await getCurrentEnforcement();

    return state?.action ?? EnforcementAction.none;
  }

  /// Returns the backend risk score when one has been supplied by the
  /// trusted server.
  Future<int?> getServerRiskScore() async {
    final state = await getCurrentEnforcement();

    return state?.riskScore;
  }

  /// Returns true only when the backend explicitly requires the account
  /// to remain blocked.
  Future<bool> shouldBlockCurrentUser() async {
    final state = await getCurrentEnforcement();

    if (state == null) {
      return false;
    }

    return state.isCurrentlyEnforced &&
        state.action != EnforcementAction.none;
  }
}

/// Server-authoritative enforcement state.
class ServerEnforcementState {
  final String uid;
  final EnforcementAction action;
  final int? riskScore;
  final String? reason;
  final DateTime? startedAt;
  final DateTime? expiresAt;
  final bool serverAuthoritative;
  final bool moderatorReviewed;

  const ServerEnforcementState({
    required this.uid,
    required this.action,
    required this.riskScore,
    required this.reason,
    required this.startedAt,
    required this.expiresAt,
    required this.serverAuthoritative,
    required this.moderatorReviewed,
  });

  bool get isCurrentlyEnforced {
    if (action == EnforcementAction.none) {
      return false;
    }

    if (expiresAt == null) {
      return true;
    }

    return DateTime.now().toUtc().isBefore(expiresAt!);
  }

  factory ServerEnforcementState.fromMap(
    Map<String, dynamic> map,
  ) {
    final actionValue = map['action']?.toString() ?? 'none';

    return ServerEnforcementState(
      uid: map['uid']?.toString() ?? '',
      action: EnforcementAction.values.firstWhere(
        (value) => value.name == actionValue,
        orElse: () => EnforcementAction.none,
      ),
      riskScore: _parseScore(map['riskScore']),
      reason: map['reason']?.toString(),
      startedAt: _parseDate(map['startedAt']),
      expiresAt: _parseDate(map['expiresAt']),
      serverAuthoritative:
          map['serverAuthoritative'] == true,
      moderatorReviewed:
          map['moderatorReviewed'] == true,
    );
  }

  static int? _parseScore(dynamic value) {
    if (value is int) {
      return value.clamp(0, 100);
    }

    if (value is num) {
      return value.toInt().clamp(0, 100);
    }

    return null;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }

    return DateTime.tryParse(value.toString())?.toUtc();
  }
}

/// Actions that may be issued by the trusted backend.
enum EnforcementAction {
  none,
  review,
  temporaryRestriction,
  permanentRestriction,
}
