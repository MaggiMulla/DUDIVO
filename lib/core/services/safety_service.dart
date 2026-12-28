import 'block_service.dart';
import 'report_service.dart';

class SafetyService {
  SafetyService._();

  static final SafetyService instance = SafetyService._();

  static const List<String> reportReasons = ReportService.allowedReasons;

  void block(String userId, String blockedUserId) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty || owner == blocked) {
      return;
    }

    BlockService.block(owner, blocked);
  }

  /// Returns true when either user has blocked the other.
  bool isBlocked(String userId, String blockedUserId) {
    return BlockService.hasBlockBetween(userId, blockedUserId);
  }

  void unblock(String userId, String blockedUserId) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty) {
      return;
    }

    BlockService.unblock(owner, blocked);
  }

  /// Canonical two-way block relationship check.
  bool hasBlockBetween(String firstUserId, String secondUserId) {
    return BlockService.hasBlockBetween(firstUserId, secondUserId);
  }

  /// Returns whether two users are allowed to interact.
  ///
  /// A block in either direction prevents interaction.
  bool canInteract({
    required String firstUserId,
    required String secondUserId,
  }) {
    return BlockService.canInteract(firstUserId, secondUserId);
  }

  /// Returns users explicitly blocked by [userId].
  List<String> blockedUsersFor(String userId) {
    final owner = userId.trim();

    if (owner.isEmpty) {
      return const <String>[];
    }

    return BlockService.allFor(owner);
  }

  /// Submits a safety report through the application's canonical
  /// Firebase-backed reporting pipeline.
  ///
  /// [userId] is retained as an explicit caller-side identity check, but
  /// ReportService remains the source of truth for the authenticated reporter.
  /// This prevents clients from impersonating another reporter.
  Future<String> report({
    required String userId,
    required String reportedUserId,
    required String reason,
    String? details,
  }) async {
    final reporter = userId.trim();
    final target = reportedUserId.trim();
    final normalizedReason = reason.trim().toLowerCase();
    final normalizedDetails = details?.trim();

    if (reporter.isEmpty) {
      throw ArgumentError('Reporter user ID cannot be empty.');
    }

    if (target.isEmpty) {
      throw ArgumentError('Reported user ID cannot be empty.');
    }

    if (reporter == target) {
      throw ArgumentError('You cannot report your own account.');
    }

    if (!ReportService.allowedReasons.contains(normalizedReason)) {
      throw ArgumentError('Invalid report reason.');
    }

    if (normalizedDetails != null && normalizedDetails.length > 2000) {
      throw ArgumentError('Report details cannot exceed 2000 characters.');
    }

    return ReportService.submitReport(
      reportedUserId: target,
      reason: normalizedReason,
      description: normalizedDetails?.isEmpty == true
          ? null
          : normalizedDetails,
    );
  }

  /// Submits a report originating from a Voice Room.
  ///
  /// Voice Room context is attached to the canonical report description while
  /// the actual report remains stored by ReportService under reports/{reportId}.
  Future<String> reportVoiceRoomUser({
    required String userId,
    required String reportedUserId,
    required String reason,
    required String roomId,
    String? roomName,
    String? details,
  }) async {
    final normalizedRoomId = roomId.trim();

    if (normalizedRoomId.isEmpty) {
      throw ArgumentError('Voice Room ID cannot be empty.');
    }

    final context = <String>[
      'Source: Circle',
      'Circle ID: $normalizedRoomId',
      if (roomName != null && roomName.trim().isNotEmpty)
        'Circle: ${roomName.trim()}',
      if (details != null && details.trim().isNotEmpty) '',
      if (details != null && details.trim().isNotEmpty) details.trim(),
    ].join('\n');

    return report(
      userId: userId,
      reportedUserId: reportedUserId,
      reason: reason,
      details: context,
    );
  }

  /// Convenience helper for checking whether the current authenticated user
  /// has already submitted a matching report.
  Future<bool> hasReported({required String reportedUserId, String? reason}) {
    return ReportService.hasReportedUser(
      reportedUserId: reportedUserId,
      reason: reason,
    );
  }
}
