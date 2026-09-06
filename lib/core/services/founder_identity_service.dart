import '../models/founder_identity.dart';
import '../models/user_profile.dart';
import 'founder_service.dart';

/// Resolves Founder identity into reusable presentation data.
class FounderIdentityService {
  FounderIdentityService._();

  static final FounderIdentityService instance =
      FounderIdentityService._();

  final FounderService _founder = FounderService.instance;

  FounderIdentity resolve(UserProfile profile) {
    final isFounder = _founder.isFounder(profile);

    return FounderIdentity.fromProfile(
      profile,
      isFounder: isFounder,
      title: _founder.identityTitle(profile),
      description: _founder.identityDescription(profile),
      badges: _founder.resolvedBadges(profile),
    );
  }

  bool shouldShowFounderBadge(UserProfile profile) {
    return _founder.isFounder(profile);
  }

  String identityTitle(UserProfile profile) {
    return _founder.identityTitle(profile);
  }

  String identityDescription(UserProfile profile) {
    return _founder.identityDescription(profile);
  }
}
