import '../models/user_profile.dart';
import 'batch7_feature_registry.dart';
import 'batch7_integration_service.dart';

/// Lightweight Batch 7 integration audit.
///
/// This does not perform destructive checks or modify user state.
/// It provides a deterministic snapshot that can be used by diagnostics,
/// developer tools, or future automated tests.
class Batch7IntegrationAuditService {
  Batch7IntegrationAuditService._();

  static final Batch7IntegrationAuditService instance =
      Batch7IntegrationAuditService._();

  final Batch7IntegrationService _integration =
      Batch7IntegrationService.instance;

  Map<String, dynamic> audit(UserProfile profile) {
    final state = _integration.resolve(profile);

    return <String, dynamic>{
      'batch': '7',
      'features': Batch7FeatureRegistry.completedFeatures,
      'state': state.toMap(),
      'safety': <String, bool>{
        'blockBypass': _integration.canBypassUserBlock(profile),
        'safetyBypass': _integration.canBypassSafety(profile),
        'circleModerationBypass': _integration.canBypassVoiceRoomModeration(
          profile,
        ),
        'universalAdminAccess': _integration.hasUniversalAdminAccess(profile),
      },
    };
  }

  bool passesSafetyBoundaryAudit(UserProfile profile) {
    return !_integration.canBypassUserBlock(profile) &&
        !_integration.canBypassSafety(profile) &&
        !_integration.canBypassVoiceRoomModeration(profile) &&
        !_integration.hasUniversalAdminAccess(profile);
  }
}
