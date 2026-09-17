import '../models/profile_visitor.dart';
import 'premium_access_service.dart';
import 'profile_visitor_service.dart';

/// Visitor visibility policy backed by the unified Premium system.
class VisitorAccessService {
  VisitorAccessService._();

  static final VisitorAccessService instance =
      VisitorAccessService._();

  final ProfileVisitorService _visitors =
      ProfileVisitorService.instance;

  final PremiumAccessService _premium =
      PremiumAccessService.instance;

  bool canAccessVisitorHistory({
    required String profileUserId,
    required String viewerUserId,
  }) {
    return _visitors.canViewVisitors(
      profileUserId: profileUserId,
      viewerUserId: viewerUserId,
      viewerIsPremium: _premium.canSeeVisitors(viewerUserId),
    );
  }

  VisitorVisibility visibilityFor(String profileUserId) {
    return _visitors.visibilityFor(profileUserId);
  }

  void setVisibility({
    required String profileUserId,
    required VisitorVisibility visibility,
  }) {
    _visitors.updateVisibility(
      profileUserId: profileUserId,
      visibility: visibility,
    );
  }
}
