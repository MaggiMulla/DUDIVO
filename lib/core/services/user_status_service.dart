import 'presence_service.dart';

class UserStatusService {
  UserStatusService._();

  static final UserStatusService instance =
      UserStatusService._();

  static final Map<String, String> _status =
      <String, String>{};

  static void update(
    String userId,
    String status,
  ) {
    final id = userId.trim();

    if (id.isEmpty) {
      return;
    }

    final value = status.trim();

    _status[id] = value;

    final normalized = value.toLowerCase();

    if (normalized == 'online') {
      PresenceService.setOnline(
        id,
        true,
      );
    } else if (normalized == 'offline') {
      PresenceService.setOnline(
        id,
        false,
      );
    }
  }

  static String get(String userId) {
    final id = userId.trim();

    if (id.isEmpty) {
      return 'offline';
    }

    return _status[id] ?? 'offline';
  }
}
