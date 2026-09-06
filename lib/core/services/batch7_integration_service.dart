import '../models/batch7_integration_state.dart';
import '../models/user_profile.dart';
import 'founder_identity_service.dart';
import 'founder_permission_service.dart';
import 'premium_access_service.dart';

/// Final integration gateway for Phase 5 Batch 7.
///
/// Batch 7 introduced several profile and identity capabilities:
///
/// - Visitors
/// - Premium appearance/access
/// - Compliments and Pulse events
/// - Founder identity
/// - Founder tool boundaries
///
/// This service intentionally centralizes feature resolution while leaving
/// authorization inside the dedicated services.
///
/// Important safety rule:
/// Founder identity and Premium entitlement never bypass blocking,
/// reporting, Circle moderation hierarchy, or other safety restrictions.
class Batch7IntegrationService {
  Batch7IntegrationService._();

  static final Batch7IntegrationService instance =
      Batch7IntegrationService._();

  final PremiumAccessService _premium =
      PremiumAccessService.instance;

  final FounderIdentityService _founderIdentity =
      FounderIdentityService.instance;

  final FounderPermissionService _founderPermissions =
      FounderPermissionService.instance;

  /// Resolves all Batch 7 feature availability for [profile].
  Batch7IntegrationState resolve(UserProfile profile) {
    final userId = profile.id;

    final premiumActive = _premium.hasPremium(userId);
    final founderIdentity =
        _founderIdentity.shouldShowFounderBadge(profile);

    return Batch7IntegrationState(
      premiumActive: premiumActive,

      // Visitor history visibility remains Premium-gated.
      visitorAccess: _premium.canSeeVisitors(userId),

      // Compliments are a normal social feature.
      // Sending/receiving authorization remains handled by
      // ComplimentService and user safety rules.
      complimentSystemAvailable: true,

      founderIdentity: founderIdentity,

      // Founder tools remain explicitly permission-gated.
      founderToolsAccess:
          _founderPermissions.canUseProductTools(profile),
    );
  }

  /// Premium avatar appearance availability.
  bool canUsePremiumAppearance(UserProfile profile) {
    return _premium.canUseAvatarShapes(profile.id);
  }

  /// Premium badge styling availability.
  bool canUsePremiumBadgeStyle(UserProfile profile) {
    return _premium.canUsePremiumBadge(profile.id);
  }

  /// Premium DM appearance availability.
  bool canUsePremiumDmColors(UserProfile profile) {
    return _premium.canUseDmColors(profile.id);
  }

  /// Premium visitor history availability.
  bool canAccessVisitorHistory(UserProfile profile) {
    return _premium.canSeeVisitors(profile.id);
  }

  /// Founder badge visibility.
  bool shouldShowFounderIdentity(UserProfile profile) {
    return _founderIdentity.shouldShowFounderBadge(profile);
  }

  /// Founder product tools access.
  ///
  /// This is intentionally NOT universal administrator access.
  bool canAccessFounderTools(UserProfile profile) {
    return _founderPermissions.canUseProductTools(profile);
  }

  // ==========================================================
  // SAFETY BOUNDARIES
  // ==========================================================

  /// Batch 7 never grants block bypass.
  bool canBypassUserBlock(UserProfile profile) {
    return false;
  }

  /// Batch 7 never grants safety/report bypass.
  bool canBypassSafety(UserProfile profile) {
    return false;
  }

  /// Batch 7 never grants Circle moderation bypass.
  bool canBypassCircleModeration(UserProfile profile) {
    return false;
  }

  /// Founder identity does not equal unrestricted administration.
  bool hasUniversalAdminAccess(UserProfile profile) {
    return false;
  }
}
