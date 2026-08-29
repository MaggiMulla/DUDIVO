import 'presence_service.dart';

class ConnectionService {
  ConnectionService._();

  static final ConnectionService instance =
      ConnectionService._();

  static void setOnline(
    String userId,
    bool online,
  ) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    PresenceService.setOnline(
      id,
      online,
    );
  }

  static Future<void> setCurrentUserOnline() async {
    await PresenceService.setCurrentUserOnline();
  }

  static Future<void> setCurrentUserOffline() async {
    await PresenceService.setCurrentUserOffline();
  }
}
