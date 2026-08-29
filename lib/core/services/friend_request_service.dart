import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/friend_request.dart';
import 'friend_service.dart';

class FriendRequestService {
  static final List<FriendRequest> _requests = <FriendRequest>[];

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static List<FriendRequest> get all =>
      List.unmodifiable(_requests);

  static DatabaseReference _userRef(String userId) {
    return _database.ref('friend_requests/$userId');
  }

  static FriendRequest? find({
    required String senderId,
    required String receiverId,
  }) {
    for (final request in _requests.reversed) {
      if (request.senderId == senderId &&
          request.receiverId == receiverId &&
          request.status == FriendRequestStatus.pending) {
        return request;
      }
    }

    return null;
  }

  static FriendRequest? findById(String id) {
    for (final request in _requests) {
      if (request.id == id) {
        return request;
      }
    }

    return null;
  }

  static FriendRequest send({
    required String senderId,
    required String receiverId,
  }) {
    final sender = senderId.trim();
    final receiver = receiverId.trim();

    final existing = find(
      senderId: sender,
      receiverId: receiver,
    );

    if (existing != null) {
      return existing;
    }

    final reverse = find(
      senderId: receiver,
      receiverId: sender,
    );

    if (reverse != null) {
      return reverse;
    }

    final request = FriendRequest(
      id: 'friend-request-${DateTime.now().microsecondsSinceEpoch}',
      senderId: sender,
      receiverId: receiver,
      status: FriendRequestStatus.pending,
      createdAt: DateTime.now(),
    );

    _requests.add(request);
    _persist(request);

    return request;
  }

  static void _persist(FriendRequest request) {
    final data = <String, Object?>{
      'id': request.id,
      'senderId': request.senderId,
      'receiverId': request.receiverId,
      'status': request.status.name,
      'createdAt':
          request.createdAt.toUtc().millisecondsSinceEpoch,
      if (request.updatedAt != null)
        'updatedAt':
            request.updatedAt!.toUtc().millisecondsSinceEpoch,
    };

    // Keep a copy under both users so incoming and outgoing
    // requests survive app restarts.
    _userRef(request.receiverId)
        .child(request.id)
        .set(data)
        .catchError((_) {});

    _userRef(request.senderId)
        .child(request.id)
        .set(data)
        .catchError((_) {});
  }

  static bool cancel(String id) {
    final index = _requests.indexWhere(
      (request) => request.id == id,
    );

    if (index == -1) {
      return false;
    }

    final updated = _requests[index].copyWith(
      status: FriendRequestStatus.cancelled,
      updatedAt: DateTime.now(),
    );

    _requests[index] = updated;
    _persist(updated);

    return true;
  }

  static bool accept(String id) {
    final index = _requests.indexWhere(
      (request) => request.id == id,
    );

    if (index == -1) {
      return false;
    }

    final updated = _requests[index].copyWith(
      status: FriendRequestStatus.accepted,
      updatedAt: DateTime.now(),
    );

    _requests[index] = updated;
    _persist(updated);

    FriendService.add(
      updated.senderId,
      updated.receiverId,
    );

    return true;
  }

  static bool decline(String id) {
    final index = _requests.indexWhere(
      (request) => request.id == id,
    );

    if (index == -1) {
      return false;
    }

    final updated = _requests[index].copyWith(
      status: FriendRequestStatus.declined,
      updatedAt: DateTime.now(),
    );

    _requests[index] = updated;
    _persist(updated);

    return true;
  }

  static List<FriendRequest> incoming(String userId) {
    return _requests
        .where(
          (request) =>
              request.receiverId == userId &&
              request.status ==
                  FriendRequestStatus.pending,
        )
        .toList(growable: false);
  }

  static List<FriendRequest> outgoing(String userId) {
    return _requests
        .where(
          (request) =>
              request.senderId == userId &&
              request.status ==
                  FriendRequestStatus.pending,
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
          request.senderId == user.uid ||
          request.receiverId == user.uid,
    );

    if (snapshot.value is! Map) {
      return;
    }

    final raw = Map<Object?, Object?>.from(
      snapshot.value as Map,
    );

    for (final entry in raw.entries) {
      if (entry.key == null || entry.value is! Map) {
        continue;
      }

      try {
        final map = Map<String, dynamic>.from(
          (entry.value as Map).map(
            (key, value) => MapEntry(
              key.toString(),
              value,
            ),
          ),
        );

        final request = FriendRequest.fromMap(map);

        // Avoid duplicate records when a request exists locally
        // from another operation.
        final existingIndex = _requests.indexWhere(
          (item) => item.id == request.id,
        );

        if (existingIndex == -1) {
          _requests.add(request);
        } else {
          _requests[existingIndex] = request;
        }
      } catch (_) {
        // Ignore malformed legacy records.
      }
    }
  }
}
