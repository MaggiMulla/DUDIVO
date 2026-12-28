import 'package:firebase_auth/firebase_auth.dart';

import 'echo_api_service.dart';

class EchoService {
  EchoService._();

  static final Map<String, Set<String>> _echoes = <String, Set<String>>{};

  static Set<String> _for(String userId) {
    return _echoes.putIfAbsent(userId, () => <String>{});
  }

  static void applyServerState(Map<String, dynamic> state) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final values = <String>{};
    final raw = state['echoes'];

    if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.key != null && entry.value == true) {
          values.add(entry.key.toString());
        }
      }
    }

    _echoes[user.uid] = values;
  }

  static Future<void> initializeCurrentUser() async {
    await refreshCurrentUser();
  }

  static Future<void> refreshCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _echoes.clear();
      return;
    }

    final state = await EchoApiService.instance.getState();
    applyServerState(state);
  }

  static bool exists(String userId, String echoUserId) {
    return _for(userId.trim()).contains(echoUserId.trim());
  }

  static List<String> allFor(String userId) {
    final values = _for(userId.trim()).toList()..sort();
    return List.unmodifiable(values);
  }

  static Future<void> remove(String userId, String echoUserId) async {
    final owner = userId.trim();
    final target = echoUserId.trim();

    if (owner.isEmpty || target.isEmpty || owner == target) {
      return;
    }

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || currentUser.uid != owner) {
      throw StateError('You can only remove your own Echo connection.');
    }

    await EchoApiService.instance.post('echo-remove', <String, dynamic>{
      'targetId': target,
    });

    await refreshCurrentUser();
  }
}
