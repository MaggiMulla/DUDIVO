import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/call_signal.dart';

/// Firebase Realtime Database transport for DUDIVO voice-call signaling.
///
/// Each user's incoming signals live under:
///
///   /call_signals/`userId`/`signalId`
///
/// The payload itself remains a CallSignal so the WebRTC/session
/// layers do not need to know anything about Firebase.
class CallSignalingService {
  CallSignalingService._();

  static final CallSignalingService instance =
      CallSignalingService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  final Map<String, List<CallSignal>> _pendingSignals =
      <String, List<CallSignal>>{};

  final Map<String, List<void Function(CallSignal)>> _listeners =
      <String, List<void Function(CallSignal)>>{};

  final Map<String, StreamSubscription<DatabaseEvent>> _subscriptions =
      <String, StreamSubscription<DatabaseEvent>>{};

  final Map<String, Set<String>> _deliveredSignalIds =
      <String, Set<String>>{};

  DatabaseReference _userSignalsRef(String userId) {
    return _database.ref('call_signals/$userId');
  }

  Future<void> send(CallSignal signal) async {
    final ref = _userSignalsRef(signal.toUserId).push();

    final payload = signal.toMap();

    // Firebase Database maps integers/strings/null naturally.
    await ref.set(payload);
  }

  List<CallSignal> getPendingSignals(
    String userId,
  ) {
    final signals = _pendingSignals[userId];

    if (signals == null || signals.isEmpty) {
      return const <CallSignal>[];
    }

    return List<CallSignal>.unmodifiable(signals);
  }

  List<CallSignal> takePendingSignals(
    String userId, {
    required String callId,
    bool Function(CallSignal signal)? where,
  }) {
    final signals = _pendingSignals[userId];

    if (signals == null || signals.isEmpty) {
      return const <CallSignal>[];
    }

    final matching = <CallSignal>[];

    signals.removeWhere((signal) {
      if (signal.callId != callId) {
        return false;
      }

      if (where != null && !where(signal)) {
        return false;
      }

      matching.add(signal);
      return true;
    });

    if (signals.isEmpty) {
      _pendingSignals.remove(userId);
    }

    return List<CallSignal>.unmodifiable(matching);
  }

  void subscribe(
    String userId,
    void Function(CallSignal) listener,
  ) {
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

    final delivered = _deliveredSignalIds.putIfAbsent(
      userId,
      () => <String>{},
    );

    final ref = _userSignalsRef(userId);

    final subscription = ref.onValue.listen(
      (event) {
        final value = event.snapshot.value;

        if (value is! Map) {
          return;
        }

        for (final entry in value.entries) {
          final signalId = entry.key.toString();

          if (delivered.contains(signalId)) {
            continue;
          }

          final raw = entry.value;

          if (raw is! Map) {
            continue;
          }

          try {
            final signal = CallSignal.fromMap(
              Map<dynamic, dynamic>.from(raw),
            );

            delivered.add(signalId);

            _pendingSignals
                .putIfAbsent(
                  userId,
                  () => <CallSignal>[],
                )
                .add(signal);

            final currentListeners = _listeners[userId];

            if (currentListeners == null) {
              continue;
            }

            for (final callback
                in List<void Function(CallSignal)>.from(
              currentListeners,
            )) {
              try {
                callback(signal);
              } catch (_) {
                // One listener must not prevent delivery to others.
              }
            }
          } catch (_) {
            // Ignore malformed signaling records.
          }
        }
      },
      onError: (_) {
        // The session will transition to failed/ended through
        // its existing WebRTC lifecycle if signaling is lost.
      },
    );

    _subscriptions[userId] = subscription;
  }

  void unsubscribe(
    String userId,
    void Function(CallSignal) listener,
  ) {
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

    _deliveredSignalIds.remove(userId);
    _pendingSignals.remove(userId);
  }

  /// Removes signaling records for [callId] belonging to [userId].
  ///
  /// Firebase rules intentionally prevent reading the complete
  /// `/call_signals` tree. Cleanup therefore operates only on the
  /// authenticated user's own signaling branch.
  Future<void> clearCall(
    String userId,
    String callId,
  ) async {
    final userRef = _userSignalsRef(userId);

    final snapshot = await userRef.get();
    final value = snapshot.value;

    if (value is Map) {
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

    final pending = _pendingSignals[userId];

    if (pending != null) {
      pending.removeWhere(
        (signal) => signal.callId == callId,
      );

      if (pending.isEmpty) {
        _pendingSignals.remove(userId);
      }
    }
  }
}
