import '../models/user_profile.dart';
import 'founder_service.dart';

/// Safe Founder permission boundary.
///
/// Founder identity is not equivalent to unrestricted moderation authority.
/// Sensitive actions must still use their dedicated moderation/safety
/// authorization paths.
class FounderPermissionService {
  FounderPermissionService._();

  static final FounderPermissionService instance = FounderPermissionService._();

  final FounderService _founder = FounderService.instance;

  bool isFounder(UserProfile profile) {
    return _founder.isFounder(profile);
  }

  bool canAccessFounderTools(UserProfile profile) {
    return _founder.canAccessFounderTools(profile);
  }

  /// Founder identity can access product-level Founder tools.
  ///
  /// This intentionally does NOT grant:
  /// - automatic Voice Room moderation
  /// - bypassing participant hierarchy
  /// - bypassing blocks
  /// - bypassing reports
  /// - bypassing safety restrictions
  /// - unrestricted account actions
  bool canUseProductTools(UserProfile profile) {
    return canAccessFounderTools(profile);
  }

  /// Founder status alone must never override a user block.
  bool canBypassUserBlock(UserProfile profile) => false;

  /// Founder status alone must never override reporting/safety workflows.
  bool canBypassSafety(UserProfile profile) => false;

  /// Voice Room moderation remains controlled by the live Voice Room authority model.
  bool canBypassVoiceRoomModeration(UserProfile profile) => false;

  /// Founder tools should not be treated as universal administrator powers.
  bool hasUniversalAdminAccess(UserProfile profile) => false;
}
