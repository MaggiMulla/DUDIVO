enum SystemRole {
  system,
}

class SystemProfile {
  final String id;
  final String name;
  final String avatar;
  final SystemRole role;
  final String bio;

  final bool isOfficial;
  final String nameColor;
  final bool isPremiumForever;
  final bool isPremium;
  final bool premiumForever;
  final bool verified;
  final double rating;
  final int callCount;
  final String profileShape;
  final String? backgroundImagePath;

  const SystemProfile({
    required this.id,
    required this.name,
    required this.avatar,
    required this.role,
    required this.bio,
    this.isOfficial = false,
    this.isPremiumForever = false,
    this.nameColor = 'default',
    this.isPremium = false,
    this.premiumForever = false,
    this.verified = false,
    this.rating = 0.0,
    this.callCount = 0,
    this.profileShape = 'circle',
    this.backgroundImagePath,
  });
}
