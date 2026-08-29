class VisitorService {
  static final Map<String, Set<String>> _visitors = {};

  static void recordVisit({
    required String profileUserId,
    required String visitorUserId,
  }) {
    if (profileUserId == visitorUserId) return;

    _visitors
        .putIfAbsent(profileUserId, () => <String>{})
        .add(visitorUserId);
  }

  static List<String> visitorsFor(String userId) {
    return List.unmodifiable(
      _visitors[userId] ?? const <String>{},
    );
  }

  static int countFor(String userId) {
    return _visitors[userId]?.length ?? 0;
  }

  static bool hasVisited({
    required String profileUserId,
    required String visitorUserId,
  }) {
    return _visitors[profileUserId]?.contains(visitorUserId) ?? false;
  }

  static void clear(String userId) {
    _visitors.remove(userId);
  }
}
