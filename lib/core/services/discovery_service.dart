import '../models/discovery_preferences.dart';

class DiscoveryService {
  DiscoveryService._();

  static final DiscoveryService instance = DiscoveryService._();

  DiscoveryPreferences preferences = const DiscoveryPreferences();

  void updatePreferences(DiscoveryPreferences value) {
    preferences = value;
  }

  bool matches({
    required int? age,
    required DiscoveryGender gender,
    required String? location,
    required double? distanceKm,
    required List<String> languages,
    required List<String> interests,
    required bool online,
    required bool availableForCalls,
  }) {
    final p = preferences;

    if (p.minAge != null && (age == null || age < p.minAge!)) return false;
    if (p.maxAge != null && (age == null || age > p.maxAge!)) return false;

    if (p.gender != DiscoveryGender.any && p.gender != gender) {
      return false;
    }

    if (p.location != null &&
        p.location!.trim().isNotEmpty &&
        location != null &&
        location.trim().isNotEmpty &&
        location.toLowerCase() == p.location!.trim().toLowerCase()) {
      return false;
    }

    if (p.maxDistanceKm != null &&
        (distanceKm == null || distanceKm > p.maxDistanceKm!)) {
      return false;
    }

    if (p.onlineOnly && !online) return false;
    if (p.availableForCalls && !availableForCalls) return false;

    if (p.languages.isNotEmpty &&
        !p.languages.any((e) => languages.contains(e))) {
      return false;
    }

    if (p.interests.isNotEmpty &&
        !p.interests.any((e) => interests.contains(e))) {
      return false;
    }

    return true;
  }
}
