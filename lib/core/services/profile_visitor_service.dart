import '../models/profile_visitor.dart';

/// Local visitor-history foundation.
///
/// Batch 7C keeps a synchronous API so existing profile UI can use visitor
/// history immediately. Persistence integration can later mirror this state
/// to Firebase without changing callers.
class ProfileVisitorService {
  ProfileVisitorService._();

  static final ProfileVisitorService instance = ProfileVisitorService._();

  final Map<String, List<ProfileVisitor>> _visitorsByProfile =
      <String, List<ProfileVisitor>>{};

  final Map<String, VisitorVisibility> _visibilityByProfile =
      <String, VisitorVisibility>{};

  String _visitorId() =>
      'visitor_${DateTime.now().microsecondsSinceEpoch}';

  VisitorVisibility visibilityFor(String profileUserId) {
    return _visibilityByProfile[profileUserId] ??
        VisitorVisibility.premiumOnly;
  }

  void updateVisibility({
    required String profileUserId,
    required VisitorVisibility visibility,
  }) {
    _visibilityByProfile[profileUserId] = visibility;
  }

  ProfileVisitor? recordVisit({
    required String profileUserId,
    required String visitorUserId,
    required String visitorName,
  }) {
    if (profileUserId.trim().isEmpty ||
        visitorUserId.trim().isEmpty ||
        profileUserId == visitorUserId) {
      return null;
    }

    final visitors = _visitorsByProfile.putIfAbsent(
      profileUserId,
      () => <ProfileVisitor>[],
    );

    // One current history entry per visitor. Revisiting refreshes timestamp.
    visitors.removeWhere(
      (visitor) => visitor.visitorUserId == visitorUserId,
    );

    final record = ProfileVisitor(
      id: _visitorId(),
      profileUserId: profileUserId,
      visitorUserId: visitorUserId,
      visitorName: visitorName.trim().isEmpty
          ? 'Anonymous visitor'
          : visitorName.trim(),
      visitedAt: DateTime.now(),
    );

    visitors.add(record);

    visitors.sort(
      (a, b) => b.visitedAt.compareTo(a.visitedAt),
    );

    return record;
  }

  List<ProfileVisitor> visitorsFor(String profileUserId) {
    final visitors = List<ProfileVisitor>.from(
      _visitorsByProfile[profileUserId] ?? const <ProfileVisitor>[],
    );

    visitors.sort(
      (a, b) => b.visitedAt.compareTo(a.visitedAt),
    );

    return List.unmodifiable(visitors);
  }

  int visitorCount(String profileUserId) {
    return visitorsFor(profileUserId).length;
  }

  bool canViewVisitors({
    required String profileUserId,
    required String viewerUserId,
    required bool viewerIsPremium,
  }) {
    // Profile owner always controls and can view their own history.
    if (profileUserId == viewerUserId) {
      final visibility = visibilityFor(profileUserId);

      return visibility != VisitorVisibility.hidden;
    }

    switch (visibilityFor(profileUserId)) {
      case VisitorVisibility.everyone:
        return true;

      case VisitorVisibility.premiumOnly:
        return viewerIsPremium;

      case VisitorVisibility.hidden:
        return false;
    }
  }

  List<ProfileVisitor> visibleVisitors({
    required String profileUserId,
    required String viewerUserId,
    required bool viewerIsPremium,
  }) {
    if (!canViewVisitors(
      profileUserId: profileUserId,
      viewerUserId: viewerUserId,
      viewerIsPremium: viewerIsPremium,
    )) {
      return const <ProfileVisitor>[];
    }

    return visitorsFor(profileUserId);
  }

  void clearVisitors(String profileUserId) {
    _visitorsByProfile.remove(profileUserId);
  }

  void clear() {
    _visitorsByProfile.clear();
    _visibilityByProfile.clear();
  }
}
