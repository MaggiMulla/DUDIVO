import 'dart:async';

import 'package:firebase_database/firebase_database.dart';

import '../models/call_request.dart';
import 'safety_service.dart';

/// Firebase-backed call request lifecycle.
///
/// Requests are stored centrally under:
///
///   /call_requests/{requestId}
///
/// The caller creates a pending request. The receiver may transition it to
/// accepted or declined. Either participant may remove the request.
class CallRequestService {
  CallRequestService._();

  static final CallRequestService instance = CallRequestService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference get _requestsRef => _database.ref('call_requests');

  DatabaseReference _requestRef(String requestId) =>
      _requestsRef.child(requestId);

  bool _isValidId(String value) => value.trim().isNotEmpty;

  void _validateRequest(CallRequest request) {
    if (!_isValidId(request.id)) {
      throw ArgumentError.value(
        request.id,
        'request.id',
        'Call request ID cannot be empty.',
      );
    }

    if (!_isValidId(request.fromUserId)) {
      throw ArgumentError.value(
        request.fromUserId,
        'request.fromUserId',
        'Caller user ID cannot be empty.',
      );
    }

    if (!_isValidId(request.toUserId)) {
      throw ArgumentError.value(
        request.toUserId,
        'request.toUserId',
        'Receiver user ID cannot be empty.',
      );
    }

    if (request.fromUserId == request.toUserId) {
      throw ArgumentError('A user cannot create a call request to themselves.');
    }
  }

  /// Creates a new pending call request.
  Future<void> publish(CallRequest request) async {
    _validateRequest(request);

    if (!SafetyService.instance.canInteract(
      firstUserId: request.fromUserId,
      secondUserId: request.toUserId,
    )) {
      throw StateError(
        'Call requests are unavailable because one of these users has been blocked.',
      );
    }

    if (request.status != CallRequestStatus.pending) {
      throw StateError('Only pending call requests can be published.');
    }

    await _requestRef(request.id).set(request.toMap());
  }

  Future<CallRequest?> getRequest(String requestId) async {
    if (!_isValidId(requestId)) {
      return null;
    }

    final snapshot = await _requestRef(requestId).get();
    final value = snapshot.value;

    if (value is! Map) {
      return null;
    }

    try {
      final request = CallRequest.fromMap(Map<dynamic, dynamic>.from(value));

      if (!_isValidId(request.id) ||
          !_isValidId(request.fromUserId) ||
          !_isValidId(request.toUserId) ||
          request.fromUserId == request.toUserId) {
        return null;
      }

      return request;
    } catch (_) {
      return null;
    }
  }

  Stream<CallRequest?> watchRequest(String requestId) {
    if (!_isValidId(requestId)) {
      return Stream<CallRequest?>.value(null);
    }

    return _requestRef(requestId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return null;
      }

      try {
        final request = CallRequest.fromMap(Map<dynamic, dynamic>.from(value));

        if (!_isValidId(request.id) ||
            !_isValidId(request.fromUserId) ||
            !_isValidId(request.toUserId) ||
            request.fromUserId == request.toUserId) {
          return null;
        }

        return request;
      } catch (_) {
        return null;
      }
    });
  }

  /// Watches only pending requests addressed to [userId].
  Stream<List<CallRequest>> incomingRequests(String userId) {
    if (!_isValidId(userId)) {
      return Stream<List<CallRequest>>.value(const <CallRequest>[]);
    }

    final query = _requestsRef.orderByChild('toUserId').equalTo(userId);

    return query.onValue.map((event) {
      final value = event.snapshot.value;

      if (value is! Map) {
        return const <CallRequest>[];
      }

      final requests = <CallRequest>[];

      for (final entry in value.entries) {
        final raw = entry.value;

        if (raw is! Map) {
          continue;
        }

        try {
          final request = CallRequest.fromMap(Map<dynamic, dynamic>.from(raw));

          if (request.id.isEmpty ||
              request.fromUserId.isEmpty ||
              request.toUserId.isEmpty ||
              request.fromUserId == request.toUserId ||
              request.toUserId != userId ||
              request.status != CallRequestStatus.pending) {
            continue;
          }

          requests.add(request);
        } catch (_) {
          // Ignore malformed Firebase records.
        }
      }

      requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return List<CallRequest>.unmodifiable(requests);
    });
  }

  /// Pending call requests automatically expire after this duration.
  static const Duration _pendingRequestLifetime = Duration(seconds: 60);

  bool _isExpired(CallRequest request) {
    if (request.status != CallRequestStatus.pending) {
      return false;
    }

    return DateTime.now().isAfter(
      request.createdAt.add(_pendingRequestLifetime),
    );
  }

  /// Returns true only for structurally valid, non-expired call requests.
  bool _isUsableRequest(CallRequest request) {
    return _isValidId(request.id) &&
        _isValidId(request.fromUserId) &&
        _isValidId(request.toUserId) &&
        request.fromUserId != request.toUserId &&
        !_isExpired(request);
  }

  /// Atomically transitions a pending request into a terminal state.
  ///
  /// Returns true only when this caller successfully performed the transition.
  /// Returns false when the request no longer exists or has already moved out
  /// of the pending state.
  Future<bool> updateStatus(String requestId, CallRequestStatus status) async {
    if (!_isValidId(requestId)) {
      throw ArgumentError.value(
        requestId,
        'requestId',
        'Call request ID cannot be empty.',
      );
    }

    if (status == CallRequestStatus.pending) {
      throw ArgumentError(
        'A finished call request cannot transition back to pending.',
      );
    }

    final result = await _requestRef(requestId).runTransaction((currentValue) {
      if (currentValue is! Map) {
        return Transaction.abort();
      }

      final data = Map<dynamic, dynamic>.from(currentValue);

      try {
        final request = CallRequest.fromMap(data);

        // Only a valid, still-pending, non-expired request may transition.
        if (!_isUsableRequest(request) ||
            request.status != CallRequestStatus.pending) {
          return Transaction.abort();
        }

        data['status'] = status.name;

        return Transaction.success(data);
      } catch (_) {
        return Transaction.abort();
      }
    });

    return result.committed;
  }

  /// Atomically accepts a request only if it is still pending.
  Future<bool> accept(String requestId) {
    return updateStatus(requestId, CallRequestStatus.accepted);
  }

  /// Atomically declines a request only if it is still pending.
  Future<bool> decline(String requestId) {
    return updateStatus(requestId, CallRequestStatus.declined);
  }

  Future<void> remove(String requestId) async {
    if (!_isValidId(requestId)) {
      return;
    }

    await _requestRef(requestId).remove();
  }

  Future<void> removeIfFinished(String requestId) async {
    final request = await getRequest(requestId);

    if (request == null || request.status != CallRequestStatus.pending) {
      await remove(requestId);
    }
  }
}
