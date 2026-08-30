import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/call_signal.dart';

/// Firebase Realtime Database transport for DUDIVO voice-call signaling.
///
/// Each user's incoming signals live under:
///
///   /call_signals/{userId}/{signalId}
///
/// Signals are append-only while active. The receiver owns cleanup of
/// their incoming branch after the call finishes.
class CallSignalingService {
  CallSignalingService._();

  static final CallSignalingService instance = CallSignalingService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  final Map<String, List<void Function(CallSignal)>> _listeners =
      <String, List<void Function(CallSignal)>>{};

  final Map<String, StreamSubscription<DatabaseEvent>> _subscriptions =
      <String, StreamSubscription<DatabaseEvent>>{};

  // Signaling events are short-lived transport messages. If a device was
  // offline during a previous call, old events must not be replayed into a
  // future session when onChildAdded attaches.
  static const Duration _maxSignalAge = Duration(minutes: 2);

  DatabaseReference _userSignalsRef(String userId) {
    return _database.ref('call_signals/$userId');
  }

  /// Sends one signaling event to the remote user's incoming queue.
  Future<void> send(CallSignal signal) async {
    if (!_isValidSignal(signal)) {
      throw ArgumentError('Cannot send an invalid call signaling event.');
    }

    if (signal.fromUserId == signal.toUserId) {
      throw ArgumentError(
        'A call signaling event cannot target the same user.',
      );
    }

    final ref = _userSignalsRef(signal.toUserId).push();

    await ref.set(signal.toMap());
  }

  bool _isExpired(CallSignal signal) {
    final age = DateTime.now().difference(signal.createdAt);

    return age > _maxSignalAge || age < const Duration(minutes: -1);
  }

  Future<void> _removeSignal(DatabaseReference reference) async {
    try {
      await reference.remove();
    } catch (_) {
      // Signal delivery must never fail because cleanup was unsuccessful.
    }
  }

  Future<void> _clearExpiredSignals(String userId) async {
    try {
      final userRef = _userSignalsRef(userId);
      final snapshot = await userRef.get();
      final value = snapshot.value;

      if (value is! Map) {
        return;
      }

      final updates = <String, Object?>{};

      for (final entry in value.entries) {
        final signalId = entry.key.toString();
        final raw = entry.value;

        if (raw is! Map) {
          updates[signalId] = null;
          continue;
        }

        try {
          final signal = CallSignal.fromMap(Map<dynamic, dynamic>.from(raw));

          if (!_isValidSignal(signal) || _isExpired(signal)) {
            updates[signalId] = null;
          }
        } catch (_) {
          updates[signalId] = null;
        }
      }

      if (updates.isNotEmpty) {
        await userRef.update(updates);
      }
    } catch (_) {
      // Expired-signal cleanup is best-effort. The listener below still
      // independently rejects stale events.
    }
  }

  /// Subscribes to incoming signals for [userId].
  ///
  /// `onChildAdded` is intentionally used instead of `onValue`.
  /// Every signal is delivered exactly once per Firebase child event,
  /// including signals that already exist when the listener attaches.
  void subscribe(String userId, void Function(CallSignal) listener) {
    final listeners = _listeners.putIfAbsent(
      userId,
      () => <void Function(CallSignal)>[],
    );

    if (!listeners.contains(listener)) {
      listeners.add(listener);
    }

    if (_subscriptions.containsKey(userId)) {
      return;
    }

    // Remove abandoned events from calls that ended while this device was
    // offline. This is intentionally best-effort.
    unawaited(_clearExpiredSignals(userId));

    final subscription = _userSignalsRef(userId).onChildAdded.listen(
      (event) {
        final raw = event.snapshot.value;

        if (raw is! Map) {
          return;
        }

        try {
          final signal = CallSignal.fromMap(Map<dynamic, dynamic>.from(raw));

          if (!_isValidSignal(signal) || _isExpired(signal)) {
            unawaited(_removeSignal(event.snapshot.ref));
            return;
          }

          final currentListeners = List<void Function(CallSignal)>.from(
            _listeners[userId] ?? const <void Function(CallSignal)>[],
          );

          for (final callback in currentListeners) {
            try {
              callback(signal);
            } catch (_) {
              // One listener must never block another listener.
            }
          }
        } catch (_) {
          // Ignore malformed signaling records.
        }
      },
      onError: (_) {
        // Individual sessions have their own connection timeout and
        // lifecycle handling. Keeping the subscription alive allows
        // Firebase to recover automatically where possible.
      },
    );

    _subscriptions[userId] = subscription;
  }

  bool _isValidSignal(CallSignal signal) {
    if (signal.callId.trim().isEmpty ||
        signal.fromUserId.trim().isEmpty ||
        signal.toUserId.trim().isEmpty) {
      return false;
    }

    if (signal.fromUserId == signal.toUserId) {
      return false;
    }

    switch (signal.type) {
      case CallSignalType.offer:
      case CallSignalType.answer:
        return signal.sdp != null && signal.sdp!.trim().isNotEmpty;

      case CallSignalType.iceCandidate:
        return signal.candidate != null && signal.candidate!.trim().isNotEmpty;

      case CallSignalType.end:
        return true;
    }
  }

  /// Removes one listener.
  ///
  /// The Firebase subscription remains alive while at least one local
  /// consumer still needs signals for this user.
  void unsubscribe(String userId, void Function(CallSignal) listener) {
    final listeners = _listeners[userId];

    if (listeners == null) {
      return;
    }

    listeners.remove(listener);

    if (listeners.isNotEmpty) {
      return;
    }

    _listeners.remove(userId);

    final subscription = _subscriptions.remove(userId);

    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  /// Removes signaling records for [callId] from [userId]'s incoming queue.
  ///
  /// Cleanup is intentionally scoped to one user's branch because Firebase
  /// security rules prevent clients from reading the complete signal tree.
  Future<void> clearCall(String userId, String callId) async {
    final userRef = _userSignalsRef(userId);

    final snapshot = await userRef.get();
    final value = snapshot.value;

    if (value is! Map) {
      return;
    }

    final updates = <String, Object?>{};

    for (final entry in value.entries) {
      final signalId = entry.key.toString();
      final raw = entry.value;

      if (raw is! Map) {
        continue;
      }

      if (raw['callId']?.toString() == callId) {
        updates[signalId] = null;
      }
    }

    if (updates.isNotEmpty) {
      await userRef.update(updates);
    }
  }

  /// Stops every active local signaling subscription.
  Future<void> dispose() async {
    final subscriptions = List<StreamSubscription<DatabaseEvent>>.from(
      _subscriptions.values,
    );

    _subscriptions.clear();
    _listeners.clear();

    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
  }
}
