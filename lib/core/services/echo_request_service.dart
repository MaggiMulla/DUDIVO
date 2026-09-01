import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/echo_request.dart';
import 'echo_service.dart';

class EchoRequestService {
  EchoRequestService._();

  static final List<EchoRequest> _requests = <EchoRequest>[];

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static List<EchoRequest> get all => List.unmodifiable(_requests);

  static DatabaseReference _userRef(String userId) {
    return _database.ref('echo_requests/$userId');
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

    return request;
  }

  static void _persist(EchoRequest request) {
    final data = request.toMap();

    _userRef(request.receiverId).child(request.id).set(data).catchError((_) {});

    _userRef(request.senderId).child(request.id).set(data).catchError((_) {});
  }

  static bool cancel(String id) {
    return _update(id, EchoRequestStatus.cancelled);
  }

  static bool accept(String id) {
    final request = findById(id);

    if (request == null) {
      return false;
    }

    final success = _update(id, EchoRequestStatus.accepted);

    if (success) {
      EchoService.add(request.senderId, request.receiverId);
    }

    return success;
  }

  static bool decline(String id) {
    return _update(id, EchoRequestStatus.declined);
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
