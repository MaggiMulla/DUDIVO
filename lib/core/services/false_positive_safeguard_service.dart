import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// Phase E — Point 5
///
/// False-positive safeguards for connected-account enforcement.
///
/// IMPORTANT:
/// Flutter never decides that two accounts belong to the same person.
/// The trusted backend produces the decision and the client only consumes
/// that decision.
///
/// Safeguards represented here include:
///   - confidence level
///   - independent signal count
///   - automatic-enforcement eligibility
///   - moderator-review requirement
///   - explicit false-positive state
///   - server-authoritative decision
///
/// Strong enforcement should require sufficient independent evidence and,
/// where appropriate, moderator review.
class FalsePositiveSafeguardService {
  FalsePositiveSafeguardService._();

  static final FalsePositiveSafeguardService instance =
      FalsePositiveSafeguardService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  static const String _path = 'enforcement_safeguards';

  /// Reads the server-authoritative safeguard decision for the current user.
  Future<FalsePositiveSafeguardResult?> getCurrentResult() async {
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

    return FalsePositiveSafeguardResult.fromMap(
      Map<String, dynamic>.from(raw),
    );
  }

  /// Whether the backend explicitly requires human review.
  Future<bool> requiresModeratorReview() async {
    final result = await getCurrentResult();

    return result?.requiresModeratorReview == true;
  }

  /// Whether the backend explicitly marked the result as a possible
  /// false positive.
  Future<bool> isPossibleFalsePositive() async {
    final result = await getCurrentResult();

    return result?.possibleFalsePositive == true;
  }

  /// Whether the server says strong automatic enforcement is allowed.
  ///
  /// This does not itself perform enforcement.
  Future<bool> isAutomaticEnforcementAllowed() async {
    final result = await getCurrentResult();

    if (result == null) {
      return false;
    }

    return result.serverAuthoritative &&
        result.automaticEnforcementAllowed &&
        !result.requiresModeratorReview &&
        !result.possibleFalsePositive;
  }

  /// Returns the server's confidence level.
  Future<SafeguardConfidence> getConfidence() async {
    final result = await getCurrentResult();

    return result?.confidence ?? SafeguardConfidence.unknown;
  }

  /// Returns the number of independent signals considered by the backend.
  Future<int> getIndependentSignalCount() async {
    final result = await getCurrentResult();

    return result?.independentSignalCount ?? 0;
  }
}

/// Server-authoritative false-positive safeguard result.
class FalsePositiveSafeguardResult {
  final String uid;
  final SafeguardConfidence confidence;
  final int independentSignalCount;
  final bool automaticEnforcementAllowed;
  final bool requiresModeratorReview;
  final bool possibleFalsePositive;
  final String? reason;
  final String? matchedAccountId;
  final DateTime? evaluatedAt;
  final bool serverAuthoritative;

  const FalsePositiveSafeguardResult({
    required this.uid,
    required this.confidence,
    required this.independentSignalCount,
    required this.automaticEnforcementAllowed,
    required this.requiresModeratorReview,
    required this.possibleFalsePositive,
    required this.reason,
    required this.matchedAccountId,
    required this.evaluatedAt,
    required this.serverAuthoritative,
  });

  factory FalsePositiveSafeguardResult.fromMap(
    Map<String, dynamic> map,
  ) {
    return FalsePositiveSafeguardResult(
      uid: map['uid']?.toString() ?? '',
      confidence: _parseConfidence(
        map['confidence']?.toString(),
      ),
      independentSignalCount:
          _parseSignalCount(map['independentSignalCount']),
      automaticEnforcementAllowed:
          map['automaticEnforcementAllowed'] == true,
      requiresModeratorReview:
          map['requiresModeratorReview'] == true,
      possibleFalsePositive:
          map['possibleFalsePositive'] == true,
      reason: map['reason']?.toString(),
      matchedAccountId: map['matchedAccountId']?.toString(),
      evaluatedAt: _parseDate(map['evaluatedAt']),
      serverAuthoritative:
          map['serverAuthoritative'] == true,
    );
  }

  static SafeguardConfidence _parseConfidence(String? value) {
    switch (value) {
      case 'low':
        return SafeguardConfidence.low;
      case 'medium':
        return SafeguardConfidence.medium;
      case 'high':
        return SafeguardConfidence.high;
      case 'confirmed':
        return SafeguardConfidence.confirmed;
      default:
        return SafeguardConfidence.unknown;
    }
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

/// Confidence assigned by the trusted backend.
enum SafeguardConfidence {
  unknown,
  low,
  medium,
  high,
  confirmed,
}
