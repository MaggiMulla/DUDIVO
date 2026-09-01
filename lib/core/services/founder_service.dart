import '../models/user_profile.dart';

/// Centralised founder identity and permission foundation.
///
/// Sensitive administrative permissions must still be enforced by
/// Firebase Security Rules or trusted server-side code.
class FounderService {
  FounderService._();

  static final FounderService instance = FounderService._();

  bool isFounder(UserProfile? profile) {
    return profile?.founder == true;
  }

  bool canAccessFounderTools(UserProfile? profile) {
    return isFounder(profile);
  }

  List<String> resolvedBadges(UserProfile profile) {
    final badges = <String>{...profile.badges};

    if (isFounder(profile)) {
      badges.add('Founder');
    }

    return badges.toList();
  }

  String identityTitle(UserProfile profile) {
    return isFounder(profile) ? 'DUDIVO Founder' : 'DUDIVO Member';
  }

  String identityDescription(UserProfile profile) {
    return isFounder(profile)
        ? 'Building and shaping the DUDIVO community.'
        : 'Part of the DUDIVO community.';
  }
}
