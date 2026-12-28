import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/pulse_item.dart';

class PulseService {
  PulseService._();

  static final PulseService instance = PulseService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  final List<PulseItem> _items = <PulseItem>[];

  final StreamController<List<PulseItem>> _controller =
      StreamController<List<PulseItem>>.broadcast();

  StreamSubscription<DatabaseEvent>? _subscription;

  bool _started = false;

  // Prevents noisy duplicate events during rapid live activity.
  final Map<String, DateTime> _recentEventKeys = <String, DateTime>{};

  Stream<List<PulseItem>> get stream => _controller.stream;

  List<PulseItem> get items {
    final copy = List<PulseItem>.from(_items);

    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return List.unmodifiable(copy);
  }

  List<PulseItem> get unreadItems => items.where((item) => !item.read).toList();

  int get unreadCount => _items.where((item) => !item.read).length;

  Future<void> start() async {
    if (_started) {
      return;
    }

    _started = true;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _emit();
      return;
    }

    final ref = _database.ref('pulse/${user.uid}');

    _subscription = ref.onValue.listen((event) {
      final value = event.snapshot.value;

      _items.clear();

      if (value is Map) {
        final raw = Map<Object?, Object?>.from(value);

        for (final entry in raw.entries) {
          if (entry.value is! Map) {
            continue;
          }

          final map = Map<Object?, Object?>.from(entry.value as Map);

          _items.add(PulseItem.fromMap(entry.key.toString(), map));
        }
      }

      _emit();
    }, onError: (_, _) {});
  }

  Future<void> restartForCurrentUser() async {
    await _subscription?.cancel();

    _subscription = null;
    _items.clear();
    _started = false;

    await start();
  }

  /// Returns a normalized duplicate-protection key.
  ///
  /// Keys are scoped by recipient and action metadata so the same event is
  /// not repeatedly written during reconnects, rebuilds, or rapid taps.
  String _normalizedDedupeKey({
    required String userId,
    required PulseType type,
    required String title,
    String? actorId,
    String? roomId,
    String? targetId,
    required Map<String, dynamic> data,
    String? dedupeKey,
  }) {
    final explicit = dedupeKey?.trim();

    if (explicit != null && explicit.isNotEmpty) {
      return '$userId:$explicit';
    }

    final action = data['action']?.toString().trim().toLowerCase() ?? '';

    return [
      userId.trim(),
      type.name,
      action,
      title.trim().toLowerCase(),
      actorId?.trim() ?? '',
      roomId?.trim() ?? '',
      targetId?.trim() ?? '',
    ].join('|');
  }

  bool _shouldSuppressDuplicate({
    required String key,
    required DateTime now,
    required Duration duration,
  }) {
    final previous = _recentEventKeys[key];

    if (previous != null && now.difference(previous) < duration) {
      return true;
    }

    _recentEventKeys[key] = now;

    _recentEventKeys.removeWhere(
      (_, timestamp) => now.difference(timestamp) > const Duration(hours: 24),
    );

    return false;
  }

  Future<void> add({
    required PulseType type,
    required String title,
    required String message,
    String? actorId,
    String? actorName,
    String? roomId,
    String? targetId,
    Map<String, dynamic> data = const {},
    String? dedupeKey,
    Duration dedupeDuration = const Duration(minutes: 10),
  }) async {
    final now = DateTime.now();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final eventKey = _normalizedDedupeKey(
      userId: user.uid,
      type: type,
      title: title,
      actorId: actorId,
      roomId: roomId,
      targetId: targetId,
      data: data,
      dedupeKey: dedupeKey,
    );

    if (_shouldSuppressDuplicate(
      key: eventKey,
      now: now,
      duration: dedupeDuration,
    )) {
      return;
    }

    final ref = _database.ref('pulse/${user.uid}').push();

    final item = PulseItem(
      id: ref.key ?? now.microsecondsSinceEpoch.toString(),
      userId: user.uid,
      type: type,
      title: title.trim(),
      message: message.trim(),
      actorId: actorId,
      actorName: actorName,
      roomId: roomId,
      targetId: targetId,
      data: data,
      createdAt: now,
      read: false,
    );

    _upsertLocal(item);

    _emit();

    try {
      await ref.set(item.toMap());
    } catch (_) {
      // Local-first behavior keeps the UI responsive.
    }
  }

  /// Adds a Pulse item to a specific user's feed.
  ///
  /// This is used for recipient-targeted events such as Voice Room activity,
  /// friend activity, achievements, and future social notifications.
  Future<void> addForUser({
    required String userId,
    required PulseType type,
    required String title,
    required String message,
    String? actorId,
    String? actorName,
    String? roomId,
    String? targetId,
    Map<String, dynamic> data = const {},
    String? dedupeKey,
    Duration dedupeDuration = const Duration(minutes: 10),
  }) async {
    final recipientId = userId.trim();

    if (recipientId.isEmpty) {
      return;
    }

    final now = DateTime.now();

    final eventKey = _normalizedDedupeKey(
      userId: recipientId,
      type: type,
      title: title,
      actorId: actorId,
      roomId: roomId,
      targetId: targetId,
      data: data,
      dedupeKey: dedupeKey,
    );

    if (_shouldSuppressDuplicate(
      key: eventKey,
      now: now,
      duration: dedupeDuration,
    )) {
      return;
    }

    final ref = _database.ref('pulse/$recipientId').push();

    final item = PulseItem(
      id: ref.key ?? now.microsecondsSinceEpoch.toString(),
      userId: recipientId,
      type: type,
      title: title.trim(),
      message: message.trim(),
      actorId: actorId,
      actorName: actorName,
      roomId: roomId,
      targetId: targetId,
      data: data,
      createdAt: now,
      read: false,
    );

    // Only update local state when this is the active user's feed.
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser?.uid == recipientId) {
      _upsertLocal(item);
      _emit();
    }

    try {
      await ref.set(item.toMap());
    } catch (_) {
      // Recipient delivery is intentionally best-effort.
      // Local UI remains responsive for the active user.
    }
  }

  /// Sends the same Pulse event to multiple recipients.
  ///
  /// Duplicate IDs are removed before delivery.
  Future<void> addForUsers({
    required Iterable<String> userIds,
    required PulseType type,
    required String title,
    required String message,
    String? actorId,
    String? actorName,
    String? roomId,
    String? targetId,
    Map<String, dynamic> data = const {},
    String? dedupeKey,
    Duration dedupeDuration = const Duration(minutes: 10),
    bool excludeActor = true,
  }) async {
    final recipients = userIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    if (excludeActor && actorId != null) {
      recipients.remove(actorId);
    }

    if (recipients.isEmpty) {
      return;
    }

    await Future.wait(
      recipients.map(
        (recipientId) => addForUser(
          userId: recipientId,
          type: type,
          title: title,
          message: message,
          actorId: actorId,
          actorName: actorName,
          roomId: roomId,
          targetId: targetId,
          data: data,
          dedupeKey: dedupeKey,
          dedupeDuration: dedupeDuration,
        ),
      ),
    );
  }

  Future<void> markRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);

    if (index < 0) {
      return;
    }

    final current = _items[index];

    if (current.read) {
      return;
    }

    final updated = current.copyWith(read: true);

    _items[index] = updated;

    _emit();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    try {
      await _database.ref('pulse/${user.uid}/$id/read').set(true);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    final unread = _items.where((item) => !item.read).toList();

    if (unread.isEmpty) {
      return;
    }

    for (var index = 0; index < _items.length; index++) {
      _items[index] = _items[index].copyWith(read: true);
    }

    _emit();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final updates = <String, Object?>{};

    for (final item in unread) {
      updates['pulse/${user.uid}/${item.id}/read'] = true;
    }

    try {
      await _database.ref().update(updates);
    } catch (_) {}
  }

  Future<void> remove(String id) async {
    _items.removeWhere((item) => item.id == id);

    _emit();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    try {
      await _database.ref('pulse/${user.uid}/$id').remove();
    } catch (_) {}
  }

  Future<void> clear() async {
    _items.clear();

    _emit();

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    try {
      await _database.ref('pulse/${user.uid}').remove();
    } catch (_) {}
  }

  void _upsertLocal(PulseItem item) {
    final index = _items.indexWhere((existing) => existing.id == item.id);

    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.insert(0, item);
    }
  }

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(items);
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _controller.close();

    _started = false;
  }
}
