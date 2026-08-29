import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// Phase E — Point 4
///
/// Re-registration detection client.
///
/// The Flutter client does NOT decide whether two accounts belong to the
/// same person. It only reads a server-authoritative result.
///
/// The trusted backend is responsible for correlation using permitted
/// signals such as:
///   - verified identity-link records
///   - device/session evidence
///   - abuse history
///   - account relationships
///   - risk signals
///
/// Strong enforcement must never be based on one weak signal alone.
class ReregistrationService {
  ReregistrationService._();

  static final ReregistrationService instance =
      ReregistrationService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  static const String _path = 'reregistration_detection';

  /// Reads the server's detection result for the current account.
  Future<ReregistrationResult?> getCurrentResult() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    final snapshot = await _database
        .ref('$_path/${user.uid}')
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return null;
    }

    final raw = Map<dynamic, dynamic>.from(
      snapshot.value as Map,
    );

    return ReregistrationResult.fromMap(
      Map<String, dynamic>.from(raw),
    );
  }

  /// Whether the trusted backend has detected a possible re-registration.
  Future<bool> isPossibleReregistration() async {
    final result = await getCurrentResult();

    return result?.possibleMatch == true;
  }

  /// Whether the server considers the result strong enough to require
  /// review.
  Future<bool> requiresReview() async {
    final result = await getCurrentResult();

    return result?.requiresReview == true;
  }

  /// Returns the server confidence score.
  ///
  /// This value is informational on the client. It must not be used by
  /// Flutter to independently impose enforcement.
  Future<int?> getConfidenceScore() async {
    final result = await getCurrentResult();

    return result?.confidenceScore;
  }

  /// Returns the number of independent signals used by the backend.
  Future<int> getSignalCount() async {
    final result = await getCurrentResult();

    return result?.signalCount ?? 0;
  }
}

/// Server-authoritative re-registration result.
class ReregistrationResult {
  final String uid;
  final bool possibleMatch;
  final bool requiresReview;
  final int? confidenceScore;
  final int signalCount;
  final String? reason;
  final String? matchedAccountId;
  final DateTime? detectedAt;
  final bool serverAuthoritative;

  const ReregistrationResult({
    required this.uid,
    required this.possibleMatch,
    required this.requiresReview,
    required this.confidenceScore,
    required this.signalCount,
    required this.reason,
    required this.matchedAccountId,
    required this.detectedAt,
    required this.serverAuthoritative,
  });

  factory ReregistrationResult.fromMap(
    Map<String, dynamic> map,
  ) {
    return ReregistrationResult(
      uid: map['uid']?.toString() ?? '',
      possibleMatch: map['possibleMatch'] == true,
      requiresReview: map['requiresReview'] == true,
      confidenceScore: _parseScore(map['confidenceScore']),
      signalCount: _parseSignalCount(map['signalCount']),
      reason: map['reason']?.toString(),
      matchedAccountId: map['matchedAccountId']?.toString(),
      detectedAt: _parseDate(map['detectedAt']),
      serverAuthoritative:
          map['serverAuthoritative'] == true,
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

  static int _parseSignalCount(dynamic value) {
    if (value is int) {
      return value < 0 ? 0 : value;
    }

    if (value is num) {
      final result = value.toInt();
      return result < 0 ? 0 : result;
    }

    return 0;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }

    return DateTime.tryParse(value.toString())?.toUtc();
  }
}
