import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/echo_request.dart';
import '../models/pulse_item.dart';
import 'echo_service.dart';
import 'pulse_service.dart';

class EchoRequestService {
  EchoRequestService._();

  static final List<EchoRequest> _requests = <EchoRequest>[];

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static List<EchoRequest> get all => List.unmodifiable(_requests);

  static DatabaseReference _userRef(String userId) {
    return _database.ref('echo_requests/$userId');
  }

  static void _dispatchPulse(Future<void> future) {
    future.catchError((_) {});
  }

  static String _displayName(String userId) {
    final value = userId.trim();

    if (value.isEmpty) {
      return 'Someone';
    }

    if (value.length <= 12) {
      return value;
    }

    return '${value.substring(0, 8)}…';
  }

  static void _notifyRequestCreated(EchoRequest request) {
    final actorName = _displayName(request.senderId);

    _dispatchPulse(
      PulseService.instance.addForUser(
        userId: request.receiverId,
        type: PulseType.social,
        title: 'New Echo request',
        message: '$actorName wants to connect with you.',
        actorId: request.senderId,
        actorName: actorName,
        targetId: request.id,
        data: <String, dynamic>{
          'event': 'echo_request',
          'requestId': request.id,
          'senderId': request.senderId,
          'receiverId': request.receiverId,
        },
        dedupeKey: 'echo-request:${request.id}',
        dedupeDuration: const Duration(days: 7),
      ),
    );
  }

  static void _notifyRequestAccepted(EchoRequest request) {
    final actorName = _displayName(request.receiverId);

    _dispatchPulse(
      PulseService.instance.addForUser(
        userId: request.senderId,
        type: PulseType.social,
        title: 'Echo request accepted',
        message: '$actorName accepted your Echo request.',
        actorId: request.receiverId,
        actorName: actorName,
        targetId: request.id,
        data: <String, dynamic>{
          'event': 'echo_accepted',
          'requestId': request.id,
          'senderId': request.senderId,
          'receiverId': request.receiverId,
        },
        dedupeKey: 'echo-accepted:${request.id}',
        dedupeDuration: const Duration(days: 7),
      ),
    );
  }

  static void _notifyRequestDeclined(EchoRequest request) {
    final actorName = _displayName(request.receiverId);

    _dispatchPulse(
      PulseService.instance.addForUser(
        userId: request.senderId,
        type: PulseType.social,
        title: 'Echo request declined',
        message: '$actorName declined your Echo request.',
        actorId: request.receiverId,
        actorName: actorName,
        targetId: request.id,
        data: <String, dynamic>{
          'event': 'echo_declined',
          'requestId': request.id,
          'senderId': request.senderId,
          'receiverId': request.receiverId,
        },
        dedupeKey: 'echo-declined:${request.id}',
        dedupeDuration: const Duration(days: 7),
      ),
    );
  }

  static void _notifyRequestCancelled(EchoRequest request) {
    final actorName = _displayName(request.senderId);

    _dispatchPulse(
      PulseService.instance.addForUser(
        userId: request.receiverId,
        type: PulseType.social,
        title: 'Echo request cancelled',
        message: '$actorName cancelled their Echo request.',
        actorId: request.senderId,
        actorName: actorName,
        targetId: request.id,
        data: <String, dynamic>{
          'event': 'echo_cancelled',
          'requestId': request.id,
          'senderId': request.senderId,
          'receiverId': request.receiverId,
        },
        dedupeKey: 'echo-cancelled:${request.id}',
        dedupeDuration: const Duration(days: 7),
      ),
    );
  }

  static EchoRequest? find({
    required String senderId,
    required String receiverId,
  }) {
    for (final request in _requests.reversed) {
      if (request.senderId == senderId &&
          request.receiverId == receiverId &&
          request.status == EchoRequestStatus.pending) {
        return request;
      }
    }

    return null;
  }

  static EchoRequest? findById(String id) {
    for (final request in _requests) {
      if (request.id == id) {
        return request;
      }
    }

    return null;
  }

  static EchoRequest send({
    required String senderId,
    required String receiverId,
  }) {
    final sender = senderId.trim();
    final receiver = receiverId.trim();

    final existing = find(senderId: sender, receiverId: receiver);

    if (existing != null) {
      return existing;
    }

    final reverse = find(senderId: receiver, receiverId: sender);

    if (reverse != null) {
      return reverse;
    }

    final request = EchoRequest(
      id: 'echo-request-${DateTime.now().microsecondsSinceEpoch}',
      senderId: sender,
      receiverId: receiver,
      status: EchoRequestStatus.pending,
      createdAt: DateTime.now(),
    );

    _requests.add(request);
    _persist(request);
    _notifyRequestCreated(request);

    return request;
  }

  static void _persist(EchoRequest request) {
    final data = request.toMap();

    _userRef(request.receiverId).child(request.id).set(data).catchError((_) {});

    _userRef(request.senderId).child(request.id).set(data).catchError((_) {});
  }

  static bool cancel(String id) {
    final request = findById(id);

    if (request == null || request.status != EchoRequestStatus.pending) {
      return false;
    }

    final success = _update(id, EchoRequestStatus.cancelled);

    if (success) {
      _notifyRequestCancelled(request);
    }

    return success;
  }

  static bool accept(String id) {
    final request = findById(id);

    if (request == null || request.status != EchoRequestStatus.pending) {
      return false;
    }

    final success = _update(id, EchoRequestStatus.accepted);

    if (success) {
      EchoService.add(request.senderId, request.receiverId);

      _notifyRequestAccepted(request);
    }

    return success;
  }

  static bool decline(String id) {
    final request = findById(id);

    if (request == null || request.status != EchoRequestStatus.pending) {
      return false;
    }

    final success = _update(id, EchoRequestStatus.declined);

    if (success) {
      _notifyRequestDeclined(request);
    }

    return success;
  }

  static bool _update(String id, EchoRequestStatus status) {
    final index = _requests.indexWhere((request) => request.id == id);

    if (index == -1) {
      return false;
    }

    final updated = _requests[index].copyWith(
      status: status,
      updatedAt: DateTime.now(),
    );

    _requests[index] = updated;
    _persist(updated);

    return true;
  }

  static List<EchoRequest> incoming(String userId) {
    return _requests
        .where(
          (request) =>
              request.receiverId == userId &&
              request.status == EchoRequestStatus.pending,
        )
        .toList(growable: false);
  }

  static List<EchoRequest> outgoing(String userId) {
    return _requests
        .where(
          (request) =>
              request.senderId == userId &&
              request.status == EchoRequestStatus.pending,
        )
        .toList(growable: false);
  }

  static Future<void> initializeCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    final snapshot = await _userRef(user.uid).get();

    _requests.removeWhere(
      (request) =>
          request.senderId == user.uid || request.receiverId == user.uid,
    );

    if (snapshot.value is! Map) {
      return;
    }

    final raw = Map<Object?, Object?>.from(snapshot.value as Map);

    for (final entry in raw.entries) {
      if (entry.value is! Map) {
        continue;
      }

      try {
        final map = Map<String, dynamic>.from(
          (entry.value as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          ),
        );

        final request = EchoRequest.fromMap(map);

        if (request.id.isEmpty) {
          continue;
        }

        final existingIndex = _requests.indexWhere(
          (item) => item.id == request.id,
        );

        if (existingIndex == -1) {
          _requests.add(request);
        } else {
          _requests[existingIndex] = request;
        }
      } catch (_) {
        // Ignore malformed records.
      }
    }
  }
}
