import 'package:firebase_database/firebase_database.dart';

import '../models/circle_moderation.dart';

class CircleModerationService {
  CircleModerationService._();

  static final CircleModerationService instance = CircleModerationService._();

  static const Duration logRetention = Duration(days: 30);

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference _recordsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/records');

  DatabaseReference _appealsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/appeals');

  DatabaseReference _logsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/logs');

  Stream<List<CircleModerationRecord>> recordsStream(String roomId) {
    return _recordsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <CircleModerationRecord>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <CircleModerationRecord>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        items.add(
          CircleModerationRecord.fromMap(
            entry.key.toString(),
            Map<Object?, Object?>.from(entry.value as Map),
          ),
        );
      }

      items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      return items;
    });
  }

  Stream<List<CircleModerationRecord>> revokedStream(String roomId) {
    return recordsStream(
      roomId,
    ).map((items) => items.where((item) => item.isRevoked).toList());
  }

  Stream<List<CircleModerationRecord>> bannedStream(String roomId) {
    return recordsStream(
      roomId,
    ).map((items) => items.where((item) => item.isBanned).toList());
  }

  Future<CircleModerationRecord?> record({
    required String roomId,
    required String userId,
  }) async {
    final snapshot = await _recordsRef(roomId).child(userId).get();

    if (snapshot.value is! Map) {
      return null;
    }

    return CircleModerationRecord.fromMap(
      userId,
      Map<Object?, Object?>.from(snapshot.value as Map),
    );
  }

  Future<CircleModerationStatus> statusFor({
    required String roomId,
    required String userId,
  }) async {
    return (await record(roomId: roomId, userId: userId))?.status ??
        CircleModerationStatus.normal;
  }

  Future<bool> isBanned({
    required String roomId,
    required String userId,
  }) async {
    return await statusFor(roomId: roomId, userId: userId) ==
        CircleModerationStatus.banned;
  }

  Future<bool> isRevoked({
    required String roomId,
    required String userId,
  }) async {
    return await statusFor(roomId: roomId, userId: userId) ==
        CircleModerationStatus.revoked;
  }

  Future<CircleModerationRecord> setStatus({
    required String roomId,
    required String userId,
    required CircleModerationStatus status,
    String? reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) async {
    final now = DateTime.now();

    final existing = await record(roomId: roomId, userId: userId);

    final item = existing == null
        ? CircleModerationRecord(
            id: userId,
            roomId: roomId,
            userId: userId,
            status: status,
            reason: reason?.trim(),
            moderatorId: moderatorId,
            moderatorName: moderatorName,
            createdAt: now,
            updatedAt: now,
          )
        : existing.copyWith(
            status: status,
            reason: reason?.trim(),
            moderatorId: moderatorId,
            moderatorName: moderatorName,
            updatedAt: now,
          );

    await _recordsRef(roomId).child(userId).set(item.toMap());

    CircleModerationActionType? action;

    switch (status) {
      case CircleModerationStatus.normal:
        action = existing?.status == CircleModerationStatus.banned
            ? CircleModerationActionType.unban
            : existing?.status == CircleModerationStatus.revoked
            ? CircleModerationActionType.unrevoke
            : null;
      case CircleModerationStatus.revoked:
        action = CircleModerationActionType.revoke;
      case CircleModerationStatus.banned:
        action = CircleModerationActionType.ban;
    }

    if (action != null) {
      await _addLog(
        roomId: roomId,
        targetUserId: userId,
        action: action,
        reason: reason,
        moderatorId: moderatorId,
        moderatorName: moderatorName,
        contextMessageIds: contextMessageIds,
      );
    }

    return item;
  }

  Future<CircleModerationRecord> revoke({
    required String roomId,
    required String userId,
    required String reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: CircleModerationStatus.revoked,
      reason: reason,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
      contextMessageIds: contextMessageIds,
    );
  }

  Future<CircleModerationRecord> ban({
    required String roomId,
    required String userId,
    required String reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: CircleModerationStatus.banned,
      reason: reason,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
      contextMessageIds: contextMessageIds,
    );
  }

  Future<CircleModerationRecord> unrevoke({
    required String roomId,
    required String userId,
    required String moderatorId,
    required String moderatorName,
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: CircleModerationStatus.normal,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
    );
  }

  Future<CircleModerationRecord> unban({
    required String roomId,
    required String userId,
    required String moderatorId,
    required String moderatorName,
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: CircleModerationStatus.normal,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
    );
  }

  Stream<List<CircleAppeal>> appealsStream(String roomId) {
    return _appealsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <CircleAppeal>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <CircleAppeal>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        items.add(
          CircleAppeal.fromMap(
            entry.key.toString(),
            Map<Object?, Object?>.from(entry.value as Map),
          ),
        );
      }

      items.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

      return items;
    });
  }

  Future<CircleAppeal> submitAppeal({
    required String roomId,
    required String userId,
    required String moderationRecordId,
    required String text,
  }) async {
    final cleaned = text.trim();

    if (cleaned.isEmpty) {
      throw ArgumentError.value(
        text,
        'text',
        'Appeal explanation cannot be empty.',
      );
    }

    final ref = _appealsRef(roomId).push();

    final appeal = CircleAppeal(
      id: ref.key ?? DateTime.now().microsecondsSinceEpoch.toString(),
      roomId: roomId,
      userId: userId,
      moderationRecordId: moderationRecordId,
      text: cleaned,
      submittedAt: DateTime.now(),
    );

    await ref.set(appeal.toMap());

    return appeal;
  }

  Future<void> reviewAppeal({
    required String roomId,
    required String appealId,
    required CircleAppealStatus status,
    required String reviewerId,
    required String reviewerName,
    String? reviewNote,
  }) async {
    if (status == CircleAppealStatus.pending) {
      throw ArgumentError('Appeal review must move beyond pending status.');
    }

    final ref = _appealsRef(roomId).child(appealId);
    final snapshot = await ref.get();

    if (snapshot.value is! Map) {
      throw StateError('Appeal not found.');
    }

    final current = CircleAppeal.fromMap(
      appealId,
      Map<Object?, Object?>.from(snapshot.value as Map),
    );

    final updated = current.copyWith(
      status: status,
      reviewedAt: DateTime.now(),
      reviewerId: reviewerId,
      reviewerName: reviewerName,
      reviewNote: reviewNote?.trim(),
    );

    await ref.set(updated.toMap());
  }

  Stream<List<CircleModerationLog>> logsStream(String roomId) {
    return _logsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <CircleModerationLog>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <CircleModerationLog>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        final log = CircleModerationLog.fromMap(
          entry.key.toString(),
          Map<Object?, Object?>.from(entry.value as Map),
        );

        if (!log.isExpired) {
          items.add(log);
        }
      }

      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return items;
    });
  }

  Future<void> cleanupExpiredLogs(String roomId) async {
    final snapshot = await _logsRef(roomId).get();

    if (snapshot.value is! Map) {
      return;
    }

    final raw = Map<Object?, Object?>.from(snapshot.value as Map);
    final updates = <String, Object?>{};

    for (final entry in raw.entries) {
      if (entry.value is! Map) {
        continue;
      }

      final log = CircleModerationLog.fromMap(
        entry.key.toString(),
        Map<Object?, Object?>.from(entry.value as Map),
      );

      if (log.isExpired) {
        updates['circleModeration/$roomId/logs/${log.id}'] = null;
      }
    }

    if (updates.isNotEmpty) {
      await _database.ref().update(updates);
    }
  }

  Future<void> deleteLog({
    required String roomId,
    required String logId,
  }) async {
    await _logsRef(roomId).child(logId).remove();
  }

  Future<void> _addLog({
    required String roomId,
    required String targetUserId,
    required CircleModerationActionType action,
    String? reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) async {
    final now = DateTime.now();
    final ref = _logsRef(roomId).push();

    final log = CircleModerationLog(
      id: ref.key ?? now.microsecondsSinceEpoch.toString(),
      roomId: roomId,
      targetUserId: targetUserId,
      action: action,
      reason: reason?.trim(),
      moderatorId: moderatorId,
      moderatorName: moderatorName,
      createdAt: now,
      expiresAt: now.add(logRetention),
      contextMessageIds: contextMessageIds,
    );

    await ref.set(log.toMap());
  }
}
