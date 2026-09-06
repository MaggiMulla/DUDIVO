/// Static registry describing completed Phase 5 Batch 7 capabilities.
///
/// Useful for diagnostics and future feature discovery without coupling
/// UI code directly to implementation details.
class Batch7FeatureRegistry {
  Batch7FeatureRegistry._();

  static const String visitors = 'visitors';
  static const String premium = 'premium';
  static const String compliments = 'compliments';
  static const String founderIdentity = 'founder_identity';

  static const List<String> completedFeatures = <String>[
    visitors,
    premium,
    compliments,
    founderIdentity,
  ];

  static bool contains(String feature) {
    return completedFeatures.contains(feature.trim().toLowerCase());
  }
}
