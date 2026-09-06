/// Final integration snapshot for Phase 5 Batch 7.
///
/// This model exposes feature availability without granting permissions.
/// Authorization remains owned by the individual feature services.
class Batch7IntegrationState {
  final bool premiumActive;
  final bool visitorAccess;
  final bool complimentSystemAvailable;
  final bool founderIdentity;
  final bool founderToolsAccess;

  const Batch7IntegrationState({
    required this.premiumActive,
    required this.visitorAccess,
    required this.complimentSystemAvailable,
    required this.founderIdentity,
    required this.founderToolsAccess,
  });

  bool get hasEnhancedProfileFeatures =>
      premiumActive || founderIdentity;

  bool get hasAnySpecialIdentity =>
      premiumActive || founderIdentity;

  Map<String, bool> toMap() {
    return <String, bool>{
      'premiumActive': premiumActive,
      'visitorAccess': visitorAccess,
      'complimentSystemAvailable': complimentSystemAvailable,
      'founderIdentity': founderIdentity,
      'founderToolsAccess': founderToolsAccess,
    };
  }
}
