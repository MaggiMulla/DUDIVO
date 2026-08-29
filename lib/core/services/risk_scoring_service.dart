import 'package:firebase_auth/firebase_auth.dart';

/// Phase E — Point 2
///
/// Client-side risk-score foundation for connected-account enforcement.
///
/// IMPORTANT:
/// This score is advisory only. The server must remain authoritative for
/// enforcement decisions. The client must never ban, suspend, or permanently
/// restrict an account based solely on this score.
class RiskScoringService {
  RiskScoringService._();

  static final RiskScoringService instance = RiskScoringService._();

  /// Risk levels used throughout the connected-account system.
  static const int lowRiskThreshold = 20;
  static const int mediumRiskThreshold = 50;
  static const int highRiskThreshold = 75;
  static const int criticalRiskThreshold = 90;

  /// Calculate an advisory risk score from connected-account signals.
  ///
  /// Every individual signal is capped and the final score is clamped to
  /// 0–100. This intentionally avoids making one weak signal decisive.
  int calculateScore({
    int identityMatches = 0,
    int deviceMatches = 0,
    int sessionMatches = 0,
    int registrationMatches = 0,
    int reportMatches = 0,
    int moderationMatches = 0,
    int suspiciousLoginMatches = 0,
    int falsePositiveSafeguards = 0,
  }) {
    var score = 0;

    score += _bounded(identityMatches, 0, 20);
    score += _bounded(deviceMatches, 0, 15);
    score += _bounded(sessionMatches, 0, 10);
    score += _bounded(registrationMatches, 0, 15);
    score += _bounded(reportMatches, 0, 10);
    score += _bounded(moderationMatches, 0, 15);
    score += _bounded(suspiciousLoginMatches, 0, 15);

    // Safeguards reduce confidence in the risk signal.
    score -= _bounded(falsePositiveSafeguards, 0, 20);

    return score.clamp(0, 100);
  }

  /// Calculates a score using the currently authenticated Firebase user.
  ///
  /// This method deliberately uses only locally available identity metadata.
  /// It does not make an enforcement decision.
  int calculateCurrentUserScore({
    int identityMatches = 0,
    int deviceMatches = 0,
    int sessionMatches = 0,
    int registrationMatches = 0,
    int reportMatches = 0,
    int moderationMatches = 0,
    int suspiciousLoginMatches = 0,
    int falsePositiveSafeguards = 0,
  }) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return 0;
    }

    return calculateScore(
      identityMatches: identityMatches,
      deviceMatches: deviceMatches,
      sessionMatches: sessionMatches,
      registrationMatches: registrationMatches,
      reportMatches: reportMatches,
      moderationMatches: moderationMatches,
      suspiciousLoginMatches: suspiciousLoginMatches,
      falsePositiveSafeguards: falsePositiveSafeguards,
    );
  }

  /// Convert a numeric score into a risk level.
  RiskLevel levelForScore(int score) {
    final normalized = score.clamp(0, 100);

    if (normalized >= criticalRiskThreshold) {
      return RiskLevel.critical;
    }

    if (normalized >= highRiskThreshold) {
      return RiskLevel.high;
    }

    if (normalized >= mediumRiskThreshold) {
      return RiskLevel.medium;
    }

    return RiskLevel.low;
  }

  /// Convenience method for obtaining the current risk level.
  RiskLevel calculateRiskLevel({
    int identityMatches = 0,
    int deviceMatches = 0,
    int sessionMatches = 0,
    int registrationMatches = 0,
    int reportMatches = 0,
    int moderationMatches = 0,
    int suspiciousLoginMatches = 0,
    int falsePositiveSafeguards = 0,
  }) {
    final score = calculateCurrentUserScore(
      identityMatches: identityMatches,
      deviceMatches: deviceMatches,
      sessionMatches: sessionMatches,
      registrationMatches: registrationMatches,
      reportMatches: reportMatches,
      moderationMatches: moderationMatches,
      suspiciousLoginMatches: suspiciousLoginMatches,
      falsePositiveSafeguards: falsePositiveSafeguards,
    );

    return levelForScore(score);
  }

  /// Returns true when the score should be reviewed by the server.
  ///
  /// This is NOT an enforcement decision.
  bool requiresServerReview(int score) {
    return score >= highRiskThreshold;
  }

  /// Returns true when the score is sufficiently strong to request a
  /// higher-confidence server-side investigation.
  ///
  /// This still does not authorize a ban or permanent restriction.
  bool requiresStrongServerReview(int score) {
    return score >= criticalRiskThreshold;
  }

  /// Creates a serializable advisory risk snapshot.
  Map<String, dynamic> buildRiskSnapshot({
    required int score,
    required String reason,
  }) {
    final normalized = score.clamp(0, 100);

    return <String, dynamic>{
      'score': normalized,
      'level': levelForScore(normalized).name,
      'reason': reason,
      'serverAuthoritative': true,
      'clientEnforcementAllowed': false,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  int _bounded(int value, int minimum, int maximum) {
    if (value < minimum) {
      return minimum;
    }

    if (value > maximum) {
      return maximum;
    }

    return value;
  }
}

/// Advisory risk classification.
///
/// These values are deliberately descriptive. They do not represent
/// automatic moderation actions.
enum RiskLevel {
  low,
  medium,
  high,
  critical,
}
