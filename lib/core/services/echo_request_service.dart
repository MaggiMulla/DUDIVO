import 'package:firebase_auth/firebase_auth.dart';

import '../models/echo_request.dart';
import '../models/pulse_item.dart';
import 'echo_api_service.dart';
import 'echo_service.dart';
import 'pulse_service.dart';

class EchoRequestService {
  EchoRequestService._();

  static final List<EchoRequest> _requests = <EchoRequest>[];

  static List<EchoRequest> get all => List.unmodifiable(_requests);

  static void _dispatchPulse(Future<void> future) {
    future.catchError((_) {});
  }

  static String _displayName(String userId) {
    final value = userId.trim();

    if (value.isEmpty) return 'Someone';
    if (value.length <= 12) return value;

    return '${value.substring(0, 8)}…';
  }

  static EchoRequest? _decodeRequest(dynamic value) {
    if (value is! Map) return null;

    try {
      final map = Map<String, dynamic>.from(
        value.map((key, item) => MapEntry(key.toString(), item)),
      );

      final request = EchoRequest.fromMap(map);
      if (request.id.isEmpty ||
          request.senderId.isEmpty ||
          request.receiverId.isEmpty) {
        return null;
      }
      return request;
    } catch (_) {
      return null;
    }
  }

  static void _applyServerState(Map<String, dynamic> state) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _requests.removeWhere(
      (request) =>
          request.senderId == user.uid || request.receiverId == user.uid,
    );

    final raw = state['requests'];
    if (raw is Map) {
      for (final entry in raw.entries) {
        final request = _decodeRequest(entry.value);
        if (request == null) continue;

        final index = _requests.indexWhere((item) => item.id == request.id);

        if (index == -1) {
          _requests.add(request);
        } else {
          _requests[index] = request;
        }
      }
    }

    EchoService.applyServerState(state);
  }

  static Future<void> initializeCurrentUser() async {
    await refreshCurrentUser();
  }

  static Future<void> refreshCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _requests.clear();
      return;
    }

    final state = await EchoApiService.instance.getState();
    _applyServerState(state);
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
      if (request.id == id) return request;
    }
    return null;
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

  static Future<EchoRequest?> send({
    required String senderId,
    required String receiverId,
  }) async {
    final sender = senderId.trim();
    final receiver = receiverId.trim();
    final user = FirebaseAuth.instance.currentUser;

    if (user == null || user.uid != sender) {
      throw StateError('Sign in as the sender to create an Echo request.');
    }
    if (receiver.isEmpty || receiver == sender) {
      throw ArgumentError('Choose another valid user.');
    }

    // Always synchronize with the server before trusting cached requests.
    await refreshCurrentUser();

    final existing = find(senderId: sender, receiverId: receiver);
    if (existing != null) return existing;

    final reverse = find(senderId: receiver, receiverId: sender);
    if (reverse != null) return reverse;

    final result = await EchoApiService.instance.post(
      'echo-send',
      <String, dynamic>{'receiverId': receiver},
    );

    await refreshCurrentUser();

    final request = _decodeRequest(result['request']);
    if (result['created'] == true && request != null) {
      _notifyRequestCreated(request);
      return request;
    }

    final requestId = result['requestId']?.toString();
    if (requestId != null && requestId.isNotEmpty) {
      return findById(requestId);
    }

    return null;
  }

  static Future<bool> _transition(String id, String action) async {
    final request = findById(id);

    final result = await EchoApiService.instance.post(
      'echo-$action',
      <String, dynamic>{'requestId': id},
    );

    final updated = _decodeRequest(result['request']);
    await refreshCurrentUser();

    if (request != null) {
      switch (action) {
        case 'accept':
          _notifyRequestAccepted(request);
          break;
        case 'decline':
          _notifyRequestDeclined(request);
          break;
        case 'cancel':
          _notifyRequestCancelled(request);
          break;
      }
    }

    return result['updated'] == true && updated != null;
  }

  static Future<bool> accept(String id) => _transition(id, 'accept');

  static Future<bool> decline(String id) => _transition(id, 'decline');

  static Future<bool> cancel(String id) => _transition(id, 'cancel');
}
