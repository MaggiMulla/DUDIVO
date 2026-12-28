import 'user_profile.dart';

/// Resolved presentation and authority information for a DUDIVO Founder.
///
/// This model intentionally separates identity from operational permissions.
/// Being a Founder does not automatically bypass user safety controls,
/// blocking rules, reporting systems, or Voice Room moderation boundaries.
class FounderIdentity {
  final String userId;
  final String displayName;
  final bool isFounder;
  final String title;
  final String description;
  final List<String> badges;

  const FounderIdentity({
    required this.userId,
    required this.displayName,
    required this.isFounder,
    required this.title,
    required this.description,
    this.badges = const <String>[],
  });

  factory FounderIdentity.fromProfile(
    UserProfile profile, {
    required bool isFounder,
    required String title,
    required String description,
    List<String> badges = const <String>[],
  }) {
    return FounderIdentity(
      userId: profile.id,
      displayName: profile.displayName,
      isFounder: isFounder,
      title: title,
      description: description,
      badges: List<String>.unmodifiable(badges),
    );
  }
}
