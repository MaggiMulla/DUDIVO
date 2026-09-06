import '../models/pulse_item.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/compliment.dart';
import 'pulse_service.dart';

/// Handles sending, receiving, and tracking profile compliments.
///
/// Compliments are recipient-owned records stored under:
/// compliments/{recipientId}/{complimentId}
///
/// Safety boundaries:
/// - Users cannot compliment themselves.
/// - Empty messages are rejected.
/// - Messages have a bounded length.
/// - Rapid duplicate compliments are suppressed.
class ComplimentService {
  ComplimentService._();

  static final ComplimentService instance = ComplimentService._();

  static const int maxMessageLength = 280;
  static const Duration duplicateWindow = Duration(minutes: 5);

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  final Map<String, List<Compliment>> _cache =
      <String, List<Compliment>>{};

  final Map<String, StreamSubscription<DatabaseEvent>> _subscriptions =
      <String, StreamSubscription<DatabaseEvent>>{};

  final StreamController<String> _changesController =
      StreamController<String>.broadcast();

  final Map<String, DateTime> _recentDuplicateKeys =
      <String, DateTime>{};

  Stream<String> get changes => _changesController.stream;

  List<Compliment> complimentsFor(String userId) {
    final list = List<Compliment>.from(
      _cache[userId.trim()] ?? const <Compliment>[],
    );

    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return List.unmodifiable(list);
  }

  int unreadCount(String userId) {
    return complimentsFor(userId).where((item) => !item.read).length;
  }

  void _emit(String userId) {
    if (!_changesController.isClosed) {
      _changesController.add(userId);
    }
  }

  bool _isDuplicate({
    required String senderId,
    required String recipientId,
    required String message,
  }) {
    final now = DateTime.now();

    final key = [
      senderId.trim(),
      recipientId.trim(),
      message.trim().toLowerCase(),
    ].join('|');

    final previous = _recentDuplicateKeys[key];

    _recentDuplicateKeys.removeWhere(
      (_, timestamp) =>
          now.difference(timestamp) > const Duration(hours: 24),
    );

    if (previous != null &&
        now.difference(previous) < duplicateWindow) {
      return true;
    }

    _recentDuplicateKeys[key] = now;
    return false;
  }

  Stream<List<Compliment>> watchCompliments(String userId) {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      return Stream<List<Compliment>>.value(
        const <Compliment>[],
      );
    }

    _startWatching(normalizedUserId);

    return changes
        .where((changedUserId) => changedUserId == normalizedUserId)
        .map((_) => complimentsFor(normalizedUserId))
        .startWith(complimentsFor(normalizedUserId));
  }

  void _startWatching(String userId) {
    if (_subscriptions.containsKey(userId)) {
      return;
    }

    final ref = _database.ref('compliments/$userId');

    _subscriptions[userId] = ref.onValue.listen(
      (event) {
        final value = event.snapshot.value;
        final next = <Compliment>[];

        if (value is Map) {
          final raw = Map<Object?, Object?>.from(value);

          for (final entry in raw.entries) {
            if (entry.value is! Map) {
              continue;
            }

            final map =
                Map<Object?, Object?>.from(entry.value as Map);

            next.add(
              Compliment.fromMap(
                entry.key.toString(),
                map,
              ),
            );
          }
        }

        _cache[userId] = next;
        _emit(userId);
      },
      onError: (_, _) {},
    );
  }

  Future<Compliment?> send({
    required String recipientId,
    required String senderName,
    required String message,
  }) async {
    final sender = FirebaseAuth.instance.currentUser;

    if (sender == null) {
      return null;
    }

    final normalizedRecipientId = recipientId.trim();
    final normalizedMessage = message.trim();
    final normalizedSenderName = senderName.trim().isEmpty
        ? 'Someone'
        : senderName.trim();

    if (normalizedRecipientId.isEmpty ||
        normalizedMessage.isEmpty ||
        normalizedMessage.length > maxMessageLength ||
        normalizedRecipientId == sender.uid) {
      return null;
    }

    if (_isDuplicate(
      senderId: sender.uid,
      recipientId: normalizedRecipientId,
      message: normalizedMessage,
    )) {
      return null;
    }

    final now = DateTime.now();

    final ref =
        _database.ref('compliments/$normalizedRecipientId').push();

    final compliment = Compliment(
      id: ref.key ?? now.microsecondsSinceEpoch.toString(),
      senderId: sender.uid,
      senderName: normalizedSenderName,
      recipientId: normalizedRecipientId,
      message: normalizedMessage,
      createdAt: now,
      read: false,
    );

    try {
      await ref.set(compliment.toMap());
    } catch (_) {
      return null;
    }

    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser?.uid == normalizedRecipientId) {
      final list = _cache.putIfAbsent(
        normalizedRecipientId,
        () => <Compliment>[],
      );

      list.removeWhere((item) => item.id == compliment.id);
      list.add(compliment);
      _emit(normalizedRecipientId);
    }

    await PulseService.instance.addForUser(
      userId: normalizedRecipientId,
      type: PulseType.social,
      title: 'You received a compliment',
      message: '$normalizedSenderName sent you a compliment.',
      actorId: sender.uid,
      actorName: normalizedSenderName,
      targetId: compliment.id,
      data: const <String, dynamic>{
        'action': 'compliment_received',
        'destination': 'profile',
      },
      dedupeKey:
          'compliment:${sender.uid}:$normalizedRecipientId:${compliment.id}',
      dedupeDuration: const Duration(seconds: 1),
    );

    return compliment;
  }

  Future<void> markRead({
    required String userId,
    required String complimentId,
  }) async {
    final normalizedUserId = userId.trim();
    final normalizedComplimentId = complimentId.trim();

    if (normalizedUserId.isEmpty ||
        normalizedComplimentId.isEmpty) {
      return;
    }

    final list = _cache[normalizedUserId];

    if (list != null) {
      final index = list.indexWhere(
        (item) => item.id == normalizedComplimentId,
      );

      if (index >= 0 && !list[index].read) {
        list[index] = list[index].copyWith(read: true);
        _emit(normalizedUserId);
      }
    }

    try {
      await _database
          .ref(
            'compliments/'
            '$normalizedUserId/'
            '$normalizedComplimentId/read',
          )
          .set(true);
    } catch (_) {}
  }

  Future<void> markAllRead(String userId) async {
    final normalizedUserId = userId.trim();

    if (normalizedUserId.isEmpty) {
      return;
    }

    final list = _cache[normalizedUserId];

    if (list == null || list.isEmpty) {
      return;
    }

    final updates = <String, Object?>{};

    for (var index = 0; index < list.length; index++) {
      if (!list[index].read) {
        updates[
          'compliments/'
          '$normalizedUserId/'
          '${list[index].id}/read'
        ] = true;

        list[index] = list[index].copyWith(read: true);
      }
    }

    _emit(normalizedUserId);

    if (updates.isEmpty) {
      return;
    }

    try {
      await _database.ref().update(updates);
    } catch (_) {}
  }

  Future<void> delete({
    required String userId,
    required String complimentId,
  }) async {
    final normalizedUserId = userId.trim();
    final normalizedComplimentId = complimentId.trim();

    if (normalizedUserId.isEmpty ||
        normalizedComplimentId.isEmpty) {
      return;
    }

    _cache[normalizedUserId]?.removeWhere(
      (item) => item.id == normalizedComplimentId,
    );

    _emit(normalizedUserId);

    try {
      await _database
          .ref(
            'compliments/'
            '$normalizedUserId/'
            '$normalizedComplimentId',
          )
          .remove();
    } catch (_) {}
  }

  Future<void> stopWatching(String userId) async {
    final normalizedUserId = userId.trim();

    final subscription =
        _subscriptions.remove(normalizedUserId);

    await subscription?.cancel();
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions.values) {
      await subscription.cancel();
    }

    _subscriptions.clear();
    _cache.clear();
    _recentDuplicateKeys.clear();

    await _changesController.close();
  }
}

extension<T> on Stream<T> {
  Stream<T> startWith(T value) async* {
    yield value;
    yield* this;
  }
}
