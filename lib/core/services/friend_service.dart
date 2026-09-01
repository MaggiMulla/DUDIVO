import 'echo_service.dart';

/// Temporary compatibility layer.
///
/// DUDIVO now calls social connections "Echoes".
/// New code should use [EchoService].
@Deprecated('Use EchoService instead.')
class FriendService {
  static bool exists(String userId, String friendId) {
    return EchoService.exists(userId, friendId);
  }

  static List<String> allFor(String userId) {
    return EchoService.allFor(userId);
  }

  static void add(String userId, String friendId) {
    EchoService.add(userId, friendId);
  }

  static void remove(String userId, String friendId) {
    EchoService.remove(userId, friendId);
  }

  static Future<void> initializeCurrentUser() {
    return EchoService.initializeCurrentUser();
  }
}
