import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
class ReportRecord {
  final String reporterId;
  final String reportedUserId;
  final String reason;
  final String? details;
  final DateTime createdAt;

  const ReportRecord({
    required this.reporterId,
    required this.reportedUserId,
    required this.reason,
    this.details,
    required this.createdAt,
  });
}


class UserReport {
  final String id;
  final String reporterId;
  final String reportedUserId;
  final String reason;
  final String? description;
  final String status;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const UserReport({
    required this.id,
    required this.reporterId,
    required this.reportedUserId,
    required this.reason,
    this.description,
    required this.status,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'reporterId': reporterId,
      'reportedUserId': reportedUserId,
      'reason': reason,
      'description': description,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory UserReport.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return UserReport(
      id: id,
      reporterId: map['reporterId']?.toString() ?? '',
      reportedUserId: map['reportedUserId']?.toString() ?? '',
      reason: map['reason']?.toString() ?? '',
      description: map['description']?.toString(),
      status: map['status']?.toString() ?? 'pending',
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: map['updatedAt'] == null
          ? null
          : DateTime.tryParse(
              map['updatedAt']?.toString() ?? '',
            ),
    );
  }
}


class ModeratorAction {
  final String id;
  final String moderatorId;
  final String targetUserId;
  final String? reportId;
  final String action;
  final String? reason;
  final DateTime createdAt;

  const ModeratorAction({
    required this.id,
    required this.moderatorId,
    required this.targetUserId,
    this.reportId,
    required this.action,
    this.reason,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'moderatorId': moderatorId,
      'targetUserId': targetUserId,
      'reportId': reportId,
      'action': action,
      'reason': reason,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ModeratorAction.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return ModeratorAction(
      id: id,
      moderatorId: map['moderatorId']?.toString() ?? '',
      targetUserId: map['targetUserId']?.toString() ?? '',
      reportId: map['reportId']?.toString(),
      action: map['action']?.toString() ?? '',
      reason: map['reason']?.toString(),
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}


class TemporaryBan {
  final String id;
  final String userId;
  final String moderatorId;
  final String? reportId;
  final String? reason;
  final DateTime createdAt;
  final DateTime expiresAt;
  final bool active;

  const TemporaryBan({
    required this.id,
    required this.userId,
    required this.moderatorId,
    this.reportId,
    this.reason,
    required this.createdAt,
    required this.expiresAt,
    required this.active,
  });

  bool get isExpired =>
      DateTime.now().toUtc().isAfter(expiresAt);

  bool get isCurrentlyActive =>
      active && !isExpired;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'moderatorId': moderatorId,
      'reportId': reportId,
      'reason': reason,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'active': active,
    };
  }

  factory TemporaryBan.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return TemporaryBan(
      id: id,
      userId: map['userId']?.toString() ?? '',
      moderatorId: map['moderatorId']?.toString() ?? '',
      reportId: map['reportId']?.toString(),
      reason: map['reason']?.toString(),
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      expiresAt: DateTime.tryParse(
            map['expiresAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      active: map['active'] == true,
    );
  }
}


class PermanentBan {
  final String id;
  final String userId;
  final String moderatorId;
  final String? reportId;
  final String? reason;
  final DateTime createdAt;
  final bool active;

  const PermanentBan({
    required this.id,
    required this.userId,
    required this.moderatorId,
    this.reportId,
    this.reason,
    required this.createdAt,
    required this.active,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'moderatorId': moderatorId,
      'reportId': reportId,
      'reason': reason,
      'createdAt': createdAt.toIso8601String(),
      'active': active,
    };
  }

  factory PermanentBan.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return PermanentBan(
      id: id,
      userId: map['userId']?.toString() ?? '',
      moderatorId: map['moderatorId']?.toString() ?? '',
      reportId: map['reportId']?.toString(),
      reason: map['reason']?.toString(),
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      active: map['active'] == true,
    );
  }
}


class BanAppeal {
  final String id;
  final String userId;
  final String banId;
  final String banType;
  final String reason;
  final String status;
  final String? reviewedBy;
  final String? reviewNote;
  final DateTime createdAt;
  final DateTime? reviewedAt;

  const BanAppeal({
    required this.id,
    required this.userId,
    required this.banId,
    required this.banType,
    required this.reason,
    required this.status,
    this.reviewedBy,
    this.reviewNote,
    required this.createdAt,
    this.reviewedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'banId': banId,
      'banType': banType,
      'reason': reason,
      'status': status,
      'reviewedBy': reviewedBy,
      'reviewNote': reviewNote,
      'createdAt': createdAt.toIso8601String(),
      'reviewedAt': reviewedAt?.toIso8601String(),
    };
  }

  factory BanAppeal.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return BanAppeal(
      id: id,
      userId: map['userId']?.toString() ?? '',
      banId: map['banId']?.toString() ?? '',
      banType: map['banType']?.toString() ?? '',
      reason: map['reason']?.toString() ?? '',
      status: map['status']?.toString() ?? 'pending',
      reviewedBy: map['reviewedBy']?.toString(),
      reviewNote: map['reviewNote']?.toString(),
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      reviewedAt: DateTime.tryParse(
        map['reviewedAt']?.toString() ?? '',
      ),
    );
  }
}


class BanHistoryEntry {
  final String id;
  final String userId;
  final String banType;
  final String status;
  final String? reason;
  final String? moderatorId;
  final String? reportId;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final DateTime? revokedAt;
  final String? revokedBy;

  const BanHistoryEntry({
    required this.id,
    required this.userId,
    required this.banType,
    required this.status,
    this.reason,
    this.moderatorId,
    this.reportId,
    required this.createdAt,
    this.expiresAt,
    this.revokedAt,
    this.revokedBy,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'banType': banType,
      'status': status,
      'reason': reason,
      'moderatorId': moderatorId,
      'reportId': reportId,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt?.toIso8601String(),
      'revokedAt': revokedAt?.toIso8601String(),
      'revokedBy': revokedBy,
    };
  }
}


class AuditLogEntry {
  final String id;
  final String action;
  final String? actorId;
  final String? targetUserId;
  final String? reportId;
  final String? banId;
  final String? appealId;
  final String? reason;
  final DateTime createdAt;

  const AuditLogEntry({
    required this.id,
    required this.action,
    this.actorId,
    this.targetUserId,
    this.reportId,
    this.banId,
    this.appealId,
    this.reason,
    required this.createdAt,
  });

  factory AuditLogEntry.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return AuditLogEntry(
      id: id,
      action: map['action']?.toString() ?? '',
      actorId: map['moderatorId']?.toString() ??
          map['actorId']?.toString(),
      targetUserId: map['targetUserId']?.toString(),
      reportId: map['reportId']?.toString(),
      banId: map['banId']?.toString(),
      appealId: map['appealId']?.toString(),
      reason: map['reason']?.toString() ??
          map['reviewNote']?.toString(),
      createdAt: DateTime.tryParse(
            map['createdAt']?.toString() ?? '',
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'action': action,
      'actorId': actorId,
      'targetUserId': targetUserId,
      'reportId': reportId,
      'banId': banId,
      'appealId': appealId,
      'reason': reason,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

class ReportService {

  /// Returns audit entries associated with the current user.
  ///
  /// The trusted backend remains responsible for determining who may
  /// create, modify, or inspect moderation audit records.
  static Future<List<AuditLogEntry>>
      getCurrentUserAuditLogs() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <AuditLogEntry>[];
    }

    final snapshot =
        await _database.ref('moderator_actions').get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <AuditLogEntry>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final logs = <AuditLogEntry>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final actorId =
          map['moderatorId']?.toString() ??
          map['actorId']?.toString();

      final targetUserId =
          map['targetUserId']?.toString();

      // Only expose records where the current user is directly
      // involved as the actor or moderation target.
      if (actorId != user.uid &&
          targetUserId != user.uid) {
        continue;
      }

      logs.add(
        AuditLogEntry.fromMap(
          entry.key.toString(),
          map,
        ),
      );
    }

    logs.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return List<AuditLogEntry>.unmodifiable(logs);
  }



  /// Returns the complete ban history for the current user.
  ///
  /// This reads historical moderation records without deleting or
  /// rewriting them. Strong enforcement remains server-side.
  static Future<List<BanHistoryEntry>>
      getCurrentUserBanHistory() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <BanHistoryEntry>[];
    }

    final result = <BanHistoryEntry>[];

    // ------------------------------------------------------------
    // Permanent bans
    // ------------------------------------------------------------
    final permanentSnapshot = await _database
        .ref('permanent_bans')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (permanentSnapshot.exists &&
        permanentSnapshot.value is Map) {
      final raw = Map<Object?, Object?>.from(
        permanentSnapshot.value as Map,
      );

      for (final entry in raw.entries) {
        if (entry.key == null || entry.value is! Map) {
          continue;
        }

        final map = Map<String, dynamic>.from(
          (entry.value as Map).map(
            (key, value) => MapEntry(
              key.toString(),
              value,
            ),
          ),
        );

        final banUserId =
            map['userId']?.toString() ?? '';

        if (banUserId != user.uid) {
          continue;
        }

        final createdAt = DateTime.tryParse(
              map['createdAt']?.toString() ?? '',
            ) ??
            DateTime.fromMillisecondsSinceEpoch(0);

        final active = map['active'] == true;

        result.add(
          BanHistoryEntry(
            id: entry.key.toString(),
            userId: user.uid,
            banType: 'permanent',
            status: active ? 'active' : 'revoked',
            reason: map['reason']?.toString(),
            moderatorId:
                map['moderatorId']?.toString(),
            reportId:
                map['reportId']?.toString(),
            createdAt: createdAt,
            revokedAt: DateTime.tryParse(
              map['revokedAt']?.toString() ?? '',
            ),
            revokedBy:
                map['revokedBy']?.toString(),
          ),
        );
      }
    }

    // ------------------------------------------------------------
    // Temporary bans
    // ------------------------------------------------------------
    final temporarySnapshot = await _database
        .ref('temporary_bans')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (temporarySnapshot.exists &&
        temporarySnapshot.value is Map) {
      final raw = Map<Object?, Object?>.from(
        temporarySnapshot.value as Map,
      );

      final now = DateTime.now().toUtc();

      for (final entry in raw.entries) {
        if (entry.key == null || entry.value is! Map) {
          continue;
        }

        final map = Map<String, dynamic>.from(
          (entry.value as Map).map(
            (key, value) => MapEntry(
              key.toString(),
              value,
            ),
          ),
        );

        final banUserId =
            map['userId']?.toString() ?? '';

        if (banUserId != user.uid) {
          continue;
        }

        final createdAt = DateTime.tryParse(
              map['createdAt']?.toString() ?? '',
            ) ??
            DateTime.fromMillisecondsSinceEpoch(0);

        final expiresAt = DateTime.tryParse(
          map['expiresAt']?.toString() ?? '',
        );

        final revokedAt = DateTime.tryParse(
          map['revokedAt']?.toString() ?? '',
        );

        String status;

        if (revokedAt != null) {
          status = 'revoked';
        } else if (expiresAt != null &&
            !expiresAt.isAfter(now)) {
          status = 'expired';
        } else {
          status = 'active';
        }

        result.add(
          BanHistoryEntry(
            id: entry.key.toString(),
            userId: user.uid,
            banType: 'temporary',
            status: status,
            reason: map['reason']?.toString(),
            moderatorId:
                map['moderatorId']?.toString(),
            reportId:
                map['reportId']?.toString(),
            createdAt: createdAt,
            expiresAt: expiresAt,
            revokedAt: revokedAt,
            revokedBy:
                map['revokedBy']?.toString(),
          ),
        );
      }
    }

    result.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return List<BanHistoryEntry>.unmodifiable(result);
  }



  /// Submit an appeal against a temporary or permanent ban.
  ///
  /// Server-side rules must verify that the caller owns the
  /// appealed account and that the ban exists.
  static Future<String> submitBanAppeal({
    required String banId,
    required String banType,
    required String reason,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError(
        'You must be signed in to submit a ban appeal.',
      );
    }

    final normalizedBanId = banId.trim();
    final normalizedType = banType.trim().toLowerCase();
    final normalizedReason = reason.trim();

    if (normalizedBanId.isEmpty) {
      throw ArgumentError('Ban ID cannot be empty.');
    }

    if (normalizedType != 'temporary' &&
        normalizedType != 'permanent') {
      throw ArgumentError(
        'Ban type must be temporary or permanent.',
      );
    }

    if (normalizedReason.isEmpty) {
      throw ArgumentError(
        'Appeal reason cannot be empty.',
      );
    }

    if (normalizedReason.length > 4000) {
      throw ArgumentError(
        'Appeal reason cannot exceed 4000 characters.',
      );
    }

    final existingSnapshot = await _database
        .ref('ban_appeals')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (existingSnapshot.exists &&
        existingSnapshot.value is Map) {
      final raw = Map<Object?, Object?>.from(
        existingSnapshot.value as Map,
      );

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        final map = Map<String, dynamic>.from(
          (entry.value as Map).map(
            (key, value) => MapEntry(
              key.toString(),
              value,
            ),
          ),
        );

        final existingBanId =
            map['banId']?.toString() ?? '';

        final existingStatus =
            map['status']?.toString() ?? '';

        if (existingBanId == normalizedBanId &&
            existingStatus == 'pending') {
          throw StateError(
            'A pending appeal already exists for this ban.',
          );
        }
      }
    }

    final now = DateTime.now().toUtc();

    final appealRef =
        _database.ref('ban_appeals').push();

    final appealId = appealRef.key;

    if (appealId == null || appealId.isEmpty) {
      throw StateError(
        'Could not create ban appeal ID.',
      );
    }

    final appeal = BanAppeal(
      id: appealId,
      userId: user.uid,
      banId: normalizedBanId,
      banType: normalizedType,
      reason: normalizedReason,
      status: 'pending',
      createdAt: now,
    );

    await appealRef.set(appeal.toMap());

    return appealId;
  }

  /// Return appeals submitted by the current user.
  static Future<List<BanAppeal>>
      getCurrentUserBanAppeals() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <BanAppeal>[];
    }

    final snapshot = await _database
        .ref('ban_appeals')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <BanAppeal>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final appeals = <BanAppeal>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final appeal = BanAppeal.fromMap(
        entry.key.toString(),
        map,
      );

      if (appeal.userId == user.uid) {
        appeals.add(appeal);
      }
    }

    appeals.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return appeals;
  }

  /// Review a ban appeal.
  ///
  /// Moderator authorization must be enforced by the trusted
  /// backend/Firebase security rules.
  static Future<void> reviewBanAppeal({
    required String appealId,
    required String status,
    String? reviewNote,
  }) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to review an appeal.',
      );
    }

    final normalizedAppealId = appealId.trim();
    final normalizedStatus = status.trim().toLowerCase();
    final normalizedNote = reviewNote?.trim();

    const allowedStatuses = <String>{
      'approved',
      'rejected',
    };

    if (normalizedAppealId.isEmpty) {
      throw ArgumentError(
        'Appeal ID cannot be empty.',
      );
    }

    if (!allowedStatuses.contains(normalizedStatus)) {
      throw ArgumentError(
        'Appeal status must be approved or rejected.',
      );
    }

    if (normalizedNote != null &&
        normalizedNote.length > 4000) {
      throw ArgumentError(
        'Review note cannot exceed 4000 characters.',
      );
    }

    final appealRef =
        _database.ref('ban_appeals/$normalizedAppealId');

    final snapshot = await appealRef.get();

    if (!snapshot.exists || snapshot.value is! Map) {
      throw StateError('Ban appeal was not found.');
    }

    final map = Map<String, dynamic>.from(
      (snapshot.value as Map).map(
        (key, value) => MapEntry(
          key.toString(),
          value,
        ),
      ),
    );

    final existingStatus =
        map['status']?.toString() ?? '';

    if (existingStatus != 'pending') {
      throw StateError(
        'This ban appeal has already been reviewed.',
      );
    }

    final now = DateTime.now().toUtc();

    await appealRef.update({
      'status': normalizedStatus,
      'reviewedBy': moderator.uid,
      'reviewNote': normalizedNote?.isEmpty == true
          ? null
          : normalizedNote,
      'reviewedAt': now.toIso8601String(),
    });

    final actionRef =
        _database.ref('moderator_actions').push();

    final actionId = actionRef.key;

    if (actionId != null && actionId.isNotEmpty) {
      await actionRef.set({
        'id': actionId,
        'moderatorId': moderator.uid,
        'targetUserId':
            map['userId']?.toString(),
        'action': 'review_ban_appeal',
        'appealId': normalizedAppealId,
        'banId': map['banId']?.toString(),
        'decision': normalizedStatus,
        'reviewNote': normalizedNote?.isEmpty == true
            ? null
            : normalizedNote,
        'createdAt': now.toIso8601String(),
      });
    }
  }



  /// Issue a permanent ban.
  ///
  /// Actual moderator authorization and enforcement must be handled
  /// by the trusted backend/Firebase security layer.
  static Future<String> issuePermanentBan({
    required String userId,
    String? reportId,
    String? reason,
  }) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to issue a permanent ban.',
      );
    }

    final moderatorId = moderator.uid.trim();
    final targetId = userId.trim();
    final normalizedReason = reason?.trim();
    final normalizedReportId = reportId?.trim();

    if (moderatorId.isEmpty) {
      throw StateError('Moderator identity is unavailable.');
    }

    if (targetId.isEmpty) {
      throw ArgumentError('Target user ID cannot be empty.');
    }

    if (targetId == moderatorId) {
      throw ArgumentError(
        'A moderator cannot permanently ban their own account.',
      );
    }

    if (normalizedReason != null &&
        normalizedReason.length > 2000) {
      throw ArgumentError(
        'Permanent ban reason cannot exceed 2000 characters.',
      );
    }

    final now = DateTime.now().toUtc();

    final banRef = _database.ref('permanent_bans').push();
    final banId = banRef.key;

    if (banId == null || banId.isEmpty) {
      throw StateError('Could not create permanent ban ID.');
    }

    final ban = PermanentBan(
      id: banId,
      userId: targetId,
      moderatorId: moderatorId,
      reportId: normalizedReportId?.isEmpty == true
          ? null
          : normalizedReportId,
      reason: normalizedReason?.isEmpty == true
          ? null
          : normalizedReason,
      createdAt: now,
      active: true,
    );

    await banRef.set(ban.toMap());

    // Record the moderation decision for auditing.
    final actionRef =
        _database.ref('moderator_actions').push();

    final actionId = actionRef.key;

    if (actionId != null && actionId.isNotEmpty) {
      await actionRef.set({
        'id': actionId,
        'moderatorId': moderatorId,
        'targetUserId': targetId,
        'reportId': normalizedReportId?.isEmpty == true
            ? null
            : normalizedReportId,
        'action': 'permanent_ban',
        'reason': normalizedReason?.isEmpty == true
            ? null
            : normalizedReason,
        'banId': banId,
        'createdAt': now.toIso8601String(),
      });
    }

    return banId;
  }

  /// Revoke an existing permanent ban.
  ///
  /// This records the reversal rather than deleting the ban record,
  /// preserving the moderation history.
  static Future<void> revokePermanentBan(
    String banId,
  ) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to revoke a permanent ban.',
      );
    }

    final id = banId.trim();

    if (id.isEmpty) {
      throw ArgumentError('Ban ID cannot be empty.');
    }

    final snapshot = await _database
        .ref('permanent_bans/$id')
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      throw StateError('Permanent ban was not found.');
    }

    final map = Map<String, dynamic>.from(
      (snapshot.value as Map).map(
        (key, value) => MapEntry(
          key.toString(),
          value,
        ),
      ),
    );

    final targetUserId =
        map['userId']?.toString() ?? '';

    if (targetUserId.isEmpty) {
      throw StateError(
        'Permanent ban has no target user.',
      );
    }

    final now = DateTime.now().toUtc();

    await _database
        .ref('permanent_bans/$id')
        .update({
      'active': false,
      'revokedAt': now.toIso8601String(),
      'revokedBy': moderator.uid,
    });

    final actionRef =
        _database.ref('moderator_actions').push();

    final actionId = actionRef.key;

    if (actionId != null && actionId.isNotEmpty) {
      await actionRef.set({
        'id': actionId,
        'moderatorId': moderator.uid,
        'targetUserId': targetUserId,
        'action': 'revoke_permanent_ban',
        'banId': id,
        'createdAt': now.toIso8601String(),
      });
    }
  }

  /// Returns active permanent bans belonging to the current user.
  static Future<List<PermanentBan>>
      getCurrentUserPermanentBans() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <PermanentBan>[];
    }

    final snapshot = await _database
        .ref('permanent_bans')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <PermanentBan>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final bans = <PermanentBan>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final ban = PermanentBan.fromMap(
        entry.key.toString(),
        map,
      );

      if (ban.userId == user.uid && ban.active) {
        bans.add(ban);
      }
    }

    bans.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return bans;
  }



  /// Issue a temporary ban.
  ///
  /// Moderator authorization must be enforced by Firebase/backend
  /// rules. The client only records the requested moderation action.
  static Future<String> issueTemporaryBan({
    required String userId,
    required Duration duration,
    String? reportId,
    String? reason,
  }) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to issue a temporary ban.',
      );
    }

    final moderatorId = moderator.uid.trim();
    final targetId = userId.trim();
    final normalizedReason = reason?.trim();
    final normalizedReportId = reportId?.trim();

    if (moderatorId.isEmpty) {
      throw StateError('Moderator identity is unavailable.');
    }

    if (targetId.isEmpty) {
      throw ArgumentError('Target user ID cannot be empty.');
    }

    if (targetId == moderatorId) {
      throw ArgumentError(
        'A moderator cannot ban their own account.',
      );
    }

    if (duration <= Duration.zero) {
      throw ArgumentError(
        'Temporary ban duration must be greater than zero.',
      );
    }

    // Prevent accidentally creating an effectively permanent ban.
    if (duration > const Duration(days: 365)) {
      throw ArgumentError(
        'Temporary ban cannot exceed 365 days.',
      );
    }

    if (normalizedReason != null &&
        normalizedReason.length > 2000) {
      throw ArgumentError(
        'Ban reason cannot exceed 2000 characters.',
      );
    }

    final now = DateTime.now().toUtc();
    final expiresAt = now.add(duration);

    final banRef = _database.ref('temporary_bans').push();
    final banId = banRef.key;

    if (banId == null || banId.isEmpty) {
      throw StateError('Could not create temporary ban ID.');
    }

    final ban = TemporaryBan(
      id: banId,
      userId: targetId,
      moderatorId: moderatorId,
      reportId: normalizedReportId?.isEmpty == true
          ? null
          : normalizedReportId,
      reason: normalizedReason?.isEmpty == true
          ? null
          : normalizedReason,
      createdAt: now,
      expiresAt: expiresAt,
      active: true,
    );

    await banRef.set(ban.toMap());

    // Also create a moderation action record so the ban is auditable.
    final actionRef =
        _database.ref('moderator_actions').push();

    final actionId = actionRef.key;

    if (actionId != null && actionId.isNotEmpty) {
      await actionRef.set({
        'id': actionId,
        'moderatorId': moderatorId,
        'targetUserId': targetId,
        'reportId': normalizedReportId?.isEmpty == true
            ? null
            : normalizedReportId,
        'action': 'temporary_ban',
        'reason': normalizedReason?.isEmpty == true
            ? null
            : normalizedReason,
        'banId': banId,
        'durationSeconds': duration.inSeconds,
        'expiresAt': expiresAt.toIso8601String(),
        'createdAt': now.toIso8601String(),
      });
    }

    return banId;
  }

  /// End an active temporary ban before its scheduled expiry.
  ///
  /// Actual moderator authorization must be enforced server-side.
  static Future<void> liftTemporaryBan(
    String banId,
  ) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to lift a temporary ban.',
      );
    }

    final id = banId.trim();

    if (id.isEmpty) {
      throw ArgumentError('Ban ID cannot be empty.');
    }

    final snapshot = await _database
        .ref('temporary_bans/$id')
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      throw StateError('Temporary ban was not found.');
    }

    final map = Map<String, dynamic>.from(
      (snapshot.value as Map).map(
        (key, value) => MapEntry(
          key.toString(),
          value,
        ),
      ),
    );

    final targetUserId =
        map['userId']?.toString() ?? '';

    if (targetUserId.isEmpty) {
      throw StateError('Temporary ban has no target user.');
    }

    final now = DateTime.now().toUtc();

    await _database
        .ref('temporary_bans/$id')
        .update({
      'active': false,
      'liftedAt': now.toIso8601String(),
      'liftedBy': moderator.uid,
    });

    final actionRef =
        _database.ref('moderator_actions').push();

    final actionId = actionRef.key;

    if (actionId != null && actionId.isNotEmpty) {
      await actionRef.set({
        'id': actionId,
        'moderatorId': moderator.uid,
        'targetUserId': targetUserId,
        'action': 'lift_temporary_ban',
        'banId': id,
        'createdAt': now.toIso8601String(),
      });
    }
  }

  /// Get active temporary bans for the current user.
  ///
  /// This is useful for displaying account status. Server-side
  /// enforcement remains authoritative.
  static Future<List<TemporaryBan>>
      getCurrentUserTemporaryBans() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const <TemporaryBan>[];
    }

    final snapshot = await _database
        .ref('temporary_bans')
        .orderByChild('userId')
        .equalTo(user.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <TemporaryBan>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final bans = <TemporaryBan>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final ban = TemporaryBan.fromMap(
        entry.key.toString(),
        map,
      );

      if (ban.userId == user.uid &&
          ban.isCurrentlyActive) {
        bans.add(ban);
      }
    }

    bans.sort(
      (a, b) => a.expiresAt.compareTo(b.expiresAt),
    );

    return bans;
  }



  static const List<String> allowedModeratorActions = <String>[
    'dismiss_report',
    'warn_user',
    'remove_content',
    'restrict_user',
  ];

  /// Record a moderator action.
  ///
  /// IMPORTANT:
  /// Actual moderator authorization must be enforced by Firebase
  /// security rules/backend. The client must never be treated as
  /// authoritative for moderator privileges.
  static Future<String> takeModeratorAction({
    required String targetUserId,
    required String action,
    String? reportId,
    String? reason,
  }) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to perform moderator actions.',
      );
    }

    final moderatorId = moderator.uid.trim();
    final targetId = targetUserId.trim();
    final normalizedAction = action.trim().toLowerCase();
    final normalizedReason = reason?.trim();

    if (moderatorId.isEmpty) {
      throw StateError('Moderator identity is unavailable.');
    }

    if (targetId.isEmpty) {
      throw ArgumentError('Target user ID cannot be empty.');
    }

    if (targetId == moderatorId) {
      throw ArgumentError(
        'A moderator cannot perform this action against their own account.',
      );
    }

    if (!allowedModeratorActions.contains(normalizedAction)) {
      throw ArgumentError('Invalid moderator action.');
    }

    if (normalizedReason != null &&
        normalizedReason.length > 2000) {
      throw ArgumentError(
        'Moderator action reason cannot exceed 2000 characters.',
      );
    }

    final actionsRef = _database.ref('moderator_actions');
    final actionRef = actionsRef.push();
    final actionId = actionRef.key;

    if (actionId == null || actionId.isEmpty) {
      throw StateError('Could not create moderator action ID.');
    }

    final moderatorAction = ModeratorAction(
      id: actionId,
      moderatorId: moderatorId,
      targetUserId: targetId,
      reportId: reportId?.trim().isEmpty == true
          ? null
          : reportId?.trim(),
      action: normalizedAction,
      reason: normalizedReason?.isEmpty == true
          ? null
          : normalizedReason,
      createdAt: DateTime.now().toUtc(),
    );

    await actionRef.set(moderatorAction.toMap());

    return actionId;
  }

  /// Update the status of a report after moderator review.
  ///
  /// Authorization must be enforced server-side/Firebase rules.
  static Future<void> updateReportStatus({
    required String reportId,
    required String status,
  }) async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError(
        'You must be signed in to update a report.',
      );
    }

    final id = reportId.trim();
    final normalizedStatus = status.trim().toLowerCase();

    if (id.isEmpty) {
      throw ArgumentError('Report ID cannot be empty.');
    }

    const allowedStatuses = <String>[
      'pending',
      'reviewing',
      'resolved',
      'dismissed',
    ];

    if (!allowedStatuses.contains(normalizedStatus)) {
      throw ArgumentError('Invalid report status.');
    }

    await _database
        .ref('reports/$id')
        .update({
      'status': normalizedStatus,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'reviewedBy': moderator.uid,
    });
  }

  /// Load moderator actions created by the current moderator.
  static Future<List<ModeratorAction>>
      getMyModeratorActions() async {
    final moderator = FirebaseAuth.instance.currentUser;

    if (moderator == null) {
      throw StateError('You must be signed in.');
    }

    final snapshot = await _database
        .ref('moderator_actions')
        .orderByChild('moderatorId')
        .equalTo(moderator.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <ModeratorAction>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final actions = <ModeratorAction>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final action = ModeratorAction.fromMap(
        entry.key.toString(),
        map,
      );

      if (action.moderatorId == moderator.uid) {
        actions.add(action);
      }
    }

    actions.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return actions;
  }



  static final FirebaseDatabase _database =
      FirebaseDatabase.instance;

  static const List<String> allowedReasons = <String>[
    'spam',
    'harassment',
    'hate',
    'sexual_content',
    'violence',
    'impersonation',
    'scam',
    'self_harm',
    'other',
  ];

  /// Submit a report against another DUDIVO user.
  ///
  /// Reports are stored under:
  /// reports/{reportId}
  ///
  /// The reporter identity is taken from FirebaseAuth rather than
  /// trusting a UID supplied by the client.
  static Future<String> submitReport({
    required String reportedUserId,
    required String reason,
    String? description,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('You must be signed in to submit a report.');
    }

    final reporterId = user.uid.trim();
    final targetId = reportedUserId.trim();
    final normalizedReason = reason.trim().toLowerCase();
    final normalizedDescription = description?.trim();

    if (reporterId.isEmpty) {
      throw StateError('Signed-in user ID is unavailable.');
    }

    if (targetId.isEmpty) {
      throw ArgumentError('Reported user ID cannot be empty.');
    }

    if (targetId == reporterId) {
      throw ArgumentError('You cannot report your own account.');
    }

    if (!allowedReasons.contains(normalizedReason)) {
      throw ArgumentError('Invalid report reason.');
    }

    if (normalizedDescription != null &&
        normalizedDescription.length > 2000) {
      throw ArgumentError(
        'Report description cannot exceed 2000 characters.',
      );
    }

    final reportsRef = _database.ref('reports');
    final reportRef = reportsRef.push();

    final reportId = reportRef.key;

    if (reportId == null || reportId.isEmpty) {
      throw StateError('Could not create a report ID.');
    }

    final report = UserReport(
      id: reportId,
      reporterId: reporterId,
      reportedUserId: targetId,
      reason: normalizedReason,
      description: normalizedDescription?.isEmpty == true
          ? null
          : normalizedDescription,
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
    );

    await reportRef.set(report.toMap());

    return reportId;
  }

  /// Load reports created by the current user.
  static Future<List<UserReport>> getMyReports() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('You must be signed in.');
    }

    final snapshot = await _database
        .ref('reports')
        .orderByChild('reporterId')
        .equalTo(user.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <UserReport>[];
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final reports = <UserReport>[];

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      final report = UserReport.fromMap(
        entry.key.toString(),
        map,
      );

      if (report.reporterId == user.uid) {
        reports.add(report);
      }
    }

    reports.sort(
      (a, b) => b.createdAt.compareTo(a.createdAt),
    );

    return reports;
  }

  /// Returns whether the current user has already reported
  /// the specified account for the supplied reason.
  static Future<bool> hasReportedUser({
    required String reportedUserId,
    String? reason,
  }) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return false;
    }

    final targetId = reportedUserId.trim();

    if (targetId.isEmpty || targetId == user.uid) {
      return false;
    }

    final snapshot = await _database
        .ref('reports')
        .orderByChild('reporterId')
        .equalTo(user.uid)
        .get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return false;
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    final normalizedReason = reason?.trim().toLowerCase();

    for (final entry in raw.entries) {
      if (entry.value is! Map) {
        continue;
      }

      final map = Map<String, dynamic>.from(
        (entry.value as Map).map(
          (key, value) => MapEntry(
            key.toString(),
            value,
          ),
        ),
      );

      if (map['reportedUserId']?.toString() != targetId) {
        continue;
      }

      if (normalizedReason == null ||
          map['reason']?.toString() == normalizedReason) {
        return true;
      }
    }

    return false;
  }


  static final List<ReportRecord> _reports = [];

  static void report({
    required String reporterId,
    required String reportedUserId,
    required String reason,
    String? details,
  }) {
    _reports.add(
      ReportRecord(
        reporterId: reporterId,
        reportedUserId: reportedUserId,
        reason: reason,
        details: details,
        createdAt: DateTime.now(),
      ),
    );
  }

  static List<ReportRecord> get reports =>
      List.unmodifiable(_reports);
}
