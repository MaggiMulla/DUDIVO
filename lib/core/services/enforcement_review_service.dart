import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// Phase E — Point 6
///
/// Moderator review before strong connected-account enforcement.
///
/// The Flutter client can:
///   - read a server-created review decision
///   - submit a request for human review
///   - expose the review state to the UI
///
/// The Flutter client CANNOT:
///   - declare an account guilty
///   - create a ban
///   - approve strong enforcement
///   - override a moderator decision
///
/// Strong enforcement remains server-authoritative.
class EnforcementReviewService {
  EnforcementReviewService._();

  static final EnforcementReviewService instance =
      EnforcementReviewService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  static const String _reviewsPath = 'enforcement_reviews';

  /// Reads the current enforcement-review state for the signed-in user.
  Future<EnforcementReview?> getCurrentReview() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    final snapshot = await _database
        .ref('$_reviewsPath/${user.uid}')
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return null;
    }

    final raw = Map<dynamic, dynamic>.from(
      snapshot.value as Map,
    );

    return EnforcementReview.fromMap(
      Map<String, dynamic>.from(raw),
    );
  }

  /// Whether the backend requires moderator review before strong
  /// enforcement can proceed.
  Future<bool> requiresModeratorReview() async {
    final review = await getCurrentReview();

    return review?.requiresModeratorReview == true;
  }

  /// Whether a moderator has completed the review.
  Future<bool> isReviewCompleted() async {
    final review = await getCurrentReview();

    return review?.status == EnforcementReviewStatus.completed;
  }

  /// Whether strong enforcement has been explicitly approved by the
  /// authoritative review process.
  Future<bool> isStrongEnforcementApproved() async {
    final review = await getCurrentReview();

    return review?.decision ==
            EnforcementReviewDecision.approved &&
        review?.serverAuthoritative == true;
  }

  /// Whether the review explicitly rejected strong enforcement.
  Future<bool> isStrongEnforcementRejected() async {
    final review = await getCurrentReview();

    return review?.decision ==
            EnforcementReviewDecision.rejected &&
        review?.serverAuthoritative == true;
  }

  /// Creates a request for moderator review.
  ///
  /// This does NOT grant permission to enforce anything.
  ///
  /// The backend should validate:
  ///   - authenticated UID
  ///   - request state
  ///   - rate limits
  ///   - duplicate requests
  ///   - abuse/fraud safeguards
  ///   - moderator authorization
  Future<void> requestModeratorReview({
    String? reason,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('No signed-in user.');
    }

    final uid = user.uid.trim();

    if (uid.isEmpty) {
      throw StateError('Authenticated user UID is empty.');
    }

    final reviewRef = _database
        .ref('$_reviewsPath/$uid');

    final existing = await reviewRef.get();

    if (existing.exists) {
      throw StateError(
        'An enforcement review already exists for this account.',
      );
    }

    await reviewRef.set({
      'uid': uid,
      'status': 'pending',
      'decision': 'pending',
      'requiresModeratorReview': true,
      'reason': reason?.trim(),
      'requestedAt': ServerValue.timestamp,
      'serverAuthoritative': false,
    });
  }

  /// Returns a user-friendly description of the current review state.
  Future<String> getStatusMessage() async {
    final review = await getCurrentReview();

    if (review == null) {
      return 'No enforcement review is currently active.';
    }

    switch (review.status) {
      case EnforcementReviewStatus.pending:
        return 'Your account is awaiting moderator review.';

      case EnforcementReviewStatus.inProgress:
        return 'Your account review is currently in progress.';

      case EnforcementReviewStatus.completed:
        switch (review.decision) {
          case EnforcementReviewDecision.approved:
            return 'The review has approved the requested enforcement action.';

          case EnforcementReviewDecision.rejected:
            return 'The review did not approve strong enforcement.';

          case EnforcementReviewDecision.pending:
            return 'The review is complete but has no final decision.';
        }

      case EnforcementReviewStatus.unknown:
        return 'The enforcement review status is unavailable.';
    }
  }
}

/// Server-authoritative enforcement review record.
class EnforcementReview {
  final String uid;
  final EnforcementReviewStatus status;
  final EnforcementReviewDecision decision;
  final bool requiresModeratorReview;
  final String? reason;
  final String? moderatorId;
  final String? matchedAccountId;
  final DateTime? requestedAt;
  final DateTime? reviewedAt;
  final String? moderatorNote;
  final bool serverAuthoritative;

  const EnforcementReview({
    required this.uid,
    required this.status,
    required this.decision,
    required this.requiresModeratorReview,
    required this.reason,
    required this.moderatorId,
    required this.matchedAccountId,
    required this.requestedAt,
    required this.reviewedAt,
    required this.moderatorNote,
    required this.serverAuthoritative,
  });

  factory EnforcementReview.fromMap(
    Map<String, dynamic> map,
  ) {
    return EnforcementReview(
      uid: map['uid']?.toString() ?? '',
      status: _parseStatus(
        map['status']?.toString(),
      ),
      decision: _parseDecision(
        map['decision']?.toString(),
      ),
      requiresModeratorReview:
          map['requiresModeratorReview'] == true,
      reason: map['reason']?.toString(),
      moderatorId: map['moderatorId']?.toString(),
      matchedAccountId:
          map['matchedAccountId']?.toString(),
      requestedAt: _parseDate(map['requestedAt']),
      reviewedAt: _parseDate(map['reviewedAt']),
      moderatorNote: map['moderatorNote']?.toString(),
      serverAuthoritative:
          map['serverAuthoritative'] == true,
    );
  }

  static EnforcementReviewStatus _parseStatus(
    String? value,
  ) {
    switch (value) {
      case 'pending':
        return EnforcementReviewStatus.pending;

      case 'in_progress':
        return EnforcementReviewStatus.inProgress;

      case 'completed':
        return EnforcementReviewStatus.completed;

      default:
        return EnforcementReviewStatus.unknown;
    }
  }

  static EnforcementReviewDecision _parseDecision(
    String? value,
  ) {
    switch (value) {
      case 'approved':
        return EnforcementReviewDecision.approved;

      case 'rejected':
        return EnforcementReviewDecision.rejected;

      default:
        return EnforcementReviewDecision.pending;
    }
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(
        value,
        isUtc: true,
      );
    }

    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        value.toInt(),
        isUtc: true,
      );
    }

    return DateTime.tryParse(
      value.toString(),
    )?.toUtc();
  }
}

enum EnforcementReviewStatus {
  pending,
  inProgress,
  completed,
  unknown,
}

enum EnforcementReviewDecision {
  pending,
  approved,
  rejected,
}
