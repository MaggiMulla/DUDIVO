import '../models/echo_request.dart';
import 'echo_request_service.dart';

/// Temporary compatibility layer.
///
/// DUDIVO now uses Echo Requests.
/// New code should use [EchoRequestService].
@Deprecated('Use EchoRequestService instead.')
class FriendRequestService {
  static List<EchoRequest> get all => EchoRequestService.all;

  static EchoRequest? find({
    required String senderId,
    required String receiverId,
  }) {
    return EchoRequestService.find(senderId: senderId, receiverId: receiverId);
  }

  static EchoRequest? findById(String id) {
    return EchoRequestService.findById(id);
  }

  static Future<EchoRequest?> send({
    required String senderId,
    required String receiverId,
  }) {
    return EchoRequestService.send(senderId: senderId, receiverId: receiverId);
  }

  static Future<bool> cancel(String id) {
    return EchoRequestService.cancel(id);
  }

  static Future<bool> accept(String id) {
    return EchoRequestService.accept(id);
  }

  static Future<bool> decline(String id) {
    return EchoRequestService.decline(id);
  }

  static List<EchoRequest> incoming(String userId) {
    return EchoRequestService.incoming(userId);
  }

  static List<EchoRequest> outgoing(String userId) {
    return EchoRequestService.outgoing(userId);
  }

  static Future<void> initializeCurrentUser() {
    return EchoRequestService.initializeCurrentUser();
  }
}
