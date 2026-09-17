import '../models/premium_profile.dart';
import 'premium_state_service.dart';

/// Single Premium entitlement gateway.
///
/// New features should ask this service instead of maintaining independent
/// Premium boolean flags.
class PremiumAccessService {
  PremiumAccessService._();

  static final PremiumAccessService instance =
      PremiumAccessService._();

  final PremiumStateService _premium =
      PremiumStateService.instance;

  PremiumProfile profile(String userId) {
    return _premium.profileFor(userId);
  }

  bool hasPremium(String userId) {
    return _premium.isPremium(userId);
  }

  bool canSeeVisitors(String userId) {
    return hasPremium(userId);
  }

  bool canUseAvatarShapes(String userId) {
    return hasPremium(userId);
  }

  bool canUsePremiumBadge(String userId) {
    return hasPremium(userId);
  }

  bool canUseDmColors(String userId) {
    return hasPremium(userId);
  }

  bool canChangeNameColor(String userId) {
    return _premium.canChangeNameColor(userId);
  }
}
