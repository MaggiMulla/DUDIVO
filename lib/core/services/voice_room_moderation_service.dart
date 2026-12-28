import 'package:firebase_database/firebase_database.dart';

import '../models/voice_room_moderation.dart';

class VoiceRoomModerationService {
  VoiceRoomModerationService._();

  static final VoiceRoomModerationService instance =
      VoiceRoomModerationService._();

  static const Duration logRetention = Duration(days: 30);

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference _recordsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/records');

  DatabaseReference _appealsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/appeals');

  DatabaseReference _logsRef(String roomId) =>
      _database.ref('circleModeration/$roomId/logs');

  Stream<List<VoiceRoomModerationRecord>> recordsStream(String roomId) {
    return _recordsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <VoiceRoomModerationRecord>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <VoiceRoomModerationRecord>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        items.add(
          VoiceRoomModerationRecord.fromMap(
            entry.key.toString(),
            Map<Object?, Object?>.from(entry.value as Map),
          ),
        );
      }

      items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      return items;
    });
  }

  Stream<List<VoiceRoomModerationRecord>> revokedStream(String roomId) {
    return recordsStream(
      roomId,
    ).map((items) => items.where((item) => item.isRevoked).toList());
  }

  Stream<List<VoiceRoomModerationRecord>> bannedStream(String roomId) {
    return recordsStream(
      roomId,
    ).map((items) => items.where((item) => item.isBanned).toList());
  }

  Future<VoiceRoomModerationRecord?> record({
    required String roomId,
    required String userId,
  }) async {
    final snapshot = await _recordsRef(roomId).child(userId).get();

    if (snapshot.value is! Map) {
      return null;
    }

    return VoiceRoomModerationRecord.fromMap(
      userId,
      Map<Object?, Object?>.from(snapshot.value as Map),
    );
  }

  Future<VoiceRoomModerationStatus> statusFor({
    required String roomId,
    required String userId,
  }) async {
    return (await record(roomId: roomId, userId: userId))?.status ??
        VoiceRoomModerationStatus.normal;
  }

  Future<bool> isBanned({
    required String roomId,
    required String userId,
  }) async {
    return await statusFor(roomId: roomId, userId: userId) ==
        VoiceRoomModerationStatus.banned;
  }

  Future<bool> isRevoked({
    required String roomId,
    required String userId,
  }) async {
    return await statusFor(roomId: roomId, userId: userId) ==
        VoiceRoomModerationStatus.revoked;
  }

  Future<VoiceRoomModerationRecord> setStatus({
    required String roomId,
    required String userId,
    required VoiceRoomModerationStatus status,
    String? reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) async {
    final now = DateTime.now();

    final existing = await record(roomId: roomId, userId: userId);

    final item = existing == null
        ? VoiceRoomModerationRecord(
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

    VoiceRoomModerationActionType? action;

    switch (status) {
      case VoiceRoomModerationStatus.normal:
        action = existing?.status == VoiceRoomModerationStatus.banned
            ? VoiceRoomModerationActionType.unban
            : existing?.status == VoiceRoomModerationStatus.revoked
            ? VoiceRoomModerationActionType.unrevoke
            : null;
      case VoiceRoomModerationStatus.revoked:
        action = VoiceRoomModerationActionType.revoke;
      case VoiceRoomModerationStatus.banned:
        action = VoiceRoomModerationActionType.ban;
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

  Future<VoiceRoomModerationRecord> revoke({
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
      status: VoiceRoomModerationStatus.revoked,
      reason: reason,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
      contextMessageIds: contextMessageIds,
    );
  }

  Future<VoiceRoomModerationRecord> ban({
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
      status: VoiceRoomModerationStatus.banned,
      reason: reason,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
      contextMessageIds: contextMessageIds,
    );
  }

  Future<VoiceRoomModerationRecord> unrevoke({
    required String roomId,
    required String userId,
    required String moderatorId,
    required String moderatorName,
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: VoiceRoomModerationStatus.normal,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
    );
  }

  Future<VoiceRoomModerationRecord> unban({
    required String roomId,
    required String userId,
    required String moderatorId,
    required String moderatorName,
  }) {
    return setStatus(
      roomId: roomId,
      userId: userId,
      status: VoiceRoomModerationStatus.normal,
      moderatorId: moderatorId,
      moderatorName: moderatorName,
    );
  }

  Stream<List<VoiceRoomAppeal>> appealsStream(String roomId) {
    return _appealsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <VoiceRoomAppeal>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <VoiceRoomAppeal>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        items.add(
          VoiceRoomAppeal.fromMap(
            entry.key.toString(),
            Map<Object?, Object?>.from(entry.value as Map),
          ),
        );
      }

      items.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

      return items;
    });
  }

  Future<VoiceRoomAppeal> submitAppeal({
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

    final appeal = VoiceRoomAppeal(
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
    required VoiceRoomAppealStatus status,
    required String reviewerId,
    required String reviewerName,
    String? reviewNote,
  }) async {
    if (status == VoiceRoomAppealStatus.pending) {
      throw ArgumentError('Appeal review must move beyond pending status.');
    }

    final ref = _appealsRef(roomId).child(appealId);
    final snapshot = await ref.get();

    if (snapshot.value is! Map) {
      throw StateError('Appeal not found.');
    }

    final current = VoiceRoomAppeal.fromMap(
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

  Stream<List<VoiceRoomModerationLog>> logsStream(String roomId) {
    return _logsRef(roomId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return <VoiceRoomModerationLog>[];
      }

      final raw = Map<Object?, Object?>.from(value);

      final items = <VoiceRoomModerationLog>[];

      for (final entry in raw.entries) {
        if (entry.value is! Map) {
          continue;
        }

        final log = VoiceRoomModerationLog.fromMap(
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

      final log = VoiceRoomModerationLog.fromMap(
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
    required VoiceRoomModerationActionType action,
    String? reason,
    required String moderatorId,
    required String moderatorName,
    List<String> contextMessageIds = const [],
  }) async {
    final now = DateTime.now();
    final ref = _logsRef(roomId).push();

    final log = VoiceRoomModerationLog(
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
