import 'package:firebase_auth/firebase_auth.dart';

import 'block_service.dart';

class SafetyService {
  SafetyService._();

  static final SafetyService instance = SafetyService._();

  void block(
    String userId,
    String blockedUserId,
  ) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty || owner == blocked) {
      return;
    }

    BlockService.block(owner, blocked);
  }

  bool isBlocked(
    String userId,
    String blockedUserId,
  ) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty) {
      return false;
    }

    return BlockService.isBlocked(owner, blocked) ||
        BlockService.isBlocked(blocked, owner);
  }

  void unblock(
    String userId,
    String blockedUserId,
  ) {
    final owner = userId.trim();
    final blocked = blockedUserId.trim();

    if (owner.isEmpty || blocked.isEmpty) {
      return;
    }

    BlockService.unblock(owner, blocked);
  }

  Future<void> report(
    String userId,
    String reportedUserId,
  ) async {
    final reporter = userId.trim();
    final reported = reportedUserId.trim();

    if (reporter.isEmpty || reported.isEmpty || reporter == reported) {
      return;
    }

    // Reporting is intentionally kept separate from blocking.
    // ReportService remains responsible for moderation records.
    //
    // Automatically blocking after every report is deliberately
    // avoided here so moderation/report semantics stay independent.
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser != null && currentUser.uid == reporter) {
      // The actual moderation record is handled by ReportService.
      // This method remains the safety abstraction boundary.
    }
  }
}
