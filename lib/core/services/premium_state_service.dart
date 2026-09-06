import 'package:flutter/material.dart';

import '../models/premium_profile.dart';

/// Supported Premium avatar shapes.
///
/// Stored in [PremiumProfile] as strings to preserve compatibility with
/// existing profile persistence.
enum PremiumAvatarShape {
  circle,
  rounded,
  squircle,
  hexagon,
}

/// Supported Premium badge appearances.
///
/// Stored in [PremiumProfile] as strings for backwards compatibility.
enum PremiumBadgeStyle {
  none,
  orbit,
  crown,
  diamond,
  founder,
}

/// Central Premium entitlement and appearance state.
///
/// The service intentionally keeps user identity outside [PremiumProfile]
/// because the existing model represents Premium settings rather than a
/// complete user record.
class PremiumStateService {
  PremiumStateService._();

  static final PremiumStateService instance = PremiumStateService._();

  /// Batch 7D requirement: Premium name color changes have a 30-day cooldown.
  static const Duration nameColorCooldown = Duration(days: 30);

  final Map<String, PremiumProfile> _profiles =
      <String, PremiumProfile>{};

  PremiumProfile profileFor(String userId) {
    return _profiles[userId] ?? const PremiumProfile();
  }

  bool isPremium(String userId) {
    return profileFor(userId).isPremium;
  }

  PremiumProfile setPremium({
    required String userId,
    bool enabled = true,
  }) {
    final current = profileFor(userId);

    final updated = current.copyWith(
      isPremium: enabled,
      showProfileVisitors: enabled
          ? current.showProfileVisitors
          : false,
      circlePasswordProtection: enabled
          ? current.circlePasswordProtection
          : false,
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumProfile updateAvatarShape({
    required String userId,
    required PremiumAvatarShape shape,
  }) {
    final current = profileFor(userId);

    if (!current.isPremium) return current;

    final updated = current.copyWith(
      avatarShape: shape.name,
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumAvatarShape avatarShapeFor(String userId) {
    final value = profileFor(userId).avatarShape;

    return PremiumAvatarShape.values.firstWhere(
      (shape) => shape.name == value,
      orElse: () => PremiumAvatarShape.squircle,
    );
  }

  PremiumProfile updateBadgeStyle({
    required String userId,
    required PremiumBadgeStyle style,
  }) {
    final current = profileFor(userId);

    if (!current.isPremium &&
        style != PremiumBadgeStyle.none &&
        style != PremiumBadgeStyle.founder) {
      return current;
    }

    final updated = current.copyWith(
      badgeStyle: style.name,
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumBadgeStyle badgeStyleFor(String userId) {
    final value = profileFor(userId).badgeStyle;

    return PremiumBadgeStyle.values.firstWhere(
      (style) => style.name == value,
      orElse: () => PremiumBadgeStyle.orbit,
    );
  }

  bool canChangeNameColor(String userId) {
    final profile = profileFor(userId);

    if (!profile.isPremium) return false;

    final lastChanged = profile.nameColorChangedAt;

    if (lastChanged == null) return true;

    return DateTime.now()
            .difference(lastChanged)
            .compareTo(nameColorCooldown) >=
        0;
  }

  Duration? remainingNameColorCooldown(String userId) {
    final profile = profileFor(userId);
    final lastChanged = profile.nameColorChangedAt;

    if (lastChanged == null) return null;

    final elapsed = DateTime.now().difference(lastChanged);

    if (elapsed >= nameColorCooldown) {
      return Duration.zero;
    }

    return nameColorCooldown - elapsed;
  }

  PremiumProfile updateNameColor({
    required String userId,
    required Color color,
  }) {
    final current = profileFor(userId);

    if (!canChangeNameColor(userId)) {
      return current;
    }

    final updated = current.copyWith(
      nameColor: color,
      nameColorChangedAt: DateTime.now(),
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumProfile updateDmBubbleColor({
    required String userId,
    required Color color,
  }) {
    final current = profileFor(userId);

    if (!current.isPremium) return current;

    final updated = current.copyWith(
      dmChatColor: color,
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumProfile setVisitorAccess({
    required String userId,
    required bool enabled,
  }) {
    final current = profileFor(userId);

    if (!current.isPremium && enabled) {
      return current;
    }

    final updated = current.copyWith(
      showProfileVisitors: enabled && current.isPremium,
    );

    _profiles[userId] = updated;
    return updated;
  }

  PremiumProfile setCircleProtection({
    required String userId,
    required bool enabled,
  }) {
    final current = profileFor(userId);

    if (!current.isPremium && enabled) {
      return current;
    }

    final updated = current.copyWith(
      circlePasswordProtection: enabled && current.isPremium,
    );

    _profiles[userId] = updated;
    return updated;
  }

  void restoreProfile({
    required String userId,
    required PremiumProfile profile,
  }) {
    _profiles[userId] = profile;
  }

  List<PremiumProfile> allProfiles() {
    return List.unmodifiable(_profiles.values);
  }

  void clear(String userId) {
    _profiles.remove(userId);
  }
}
