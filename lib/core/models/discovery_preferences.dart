enum DiscoveryGender { any, male, female, nonBinary }

class DiscoveryPreferences {
  final int? minAge;
  final int? maxAge;
  final DiscoveryGender gender;
  final String? location;
  final double? maxDistanceKm;
  final List<String> languages;
  final List<String> interests;
  final bool onlineOnly;
  final bool availableForCalls;

  const DiscoveryPreferences({
    this.minAge,
    this.maxAge,
    this.gender = DiscoveryGender.any,
    this.location,
    this.maxDistanceKm,
    this.languages = const [],
    this.interests = const [],
    this.onlineOnly = false,
    this.availableForCalls = false,
  });

  DiscoveryPreferences copyWith({
    int? minAge,
    int? maxAge,
    DiscoveryGender? gender,
    String? location,
    double? maxDistanceKm,
    List<String>? languages,
    List<String>? interests,
    bool? onlineOnly,
    bool? availableForCalls,
  }) {
    return DiscoveryPreferences(
      minAge: minAge ?? this.minAge,
      maxAge: maxAge ?? this.maxAge,
      gender: gender ?? this.gender,
      location: location ?? this.location,
      maxDistanceKm: maxDistanceKm ?? this.maxDistanceKm,
      languages: languages ?? this.languages,
      interests: interests ?? this.interests,
      onlineOnly: onlineOnly ?? this.onlineOnly,
      availableForCalls: availableForCalls ?? this.availableForCalls,
    );
  }
}
