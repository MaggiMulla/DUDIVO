import 'package:flutter/material.dart';

class PremiumProfile {
  String avatarShape;
  String badgeStyle;
  Color? nameColor;
  Color? dmChatColor;
  bool showProfileVisitors;
  bool circlePasswordProtection;

  PremiumProfile({
    this.avatarShape = 'circle',
    this.badgeStyle = 'orbit',
    this.nameColor,
    this.dmChatColor,
    this.showProfileVisitors = true,
    this.circlePasswordProtection = false,
  });

  bool get canChangeNameColor {
    return PremiumService.instance.canChangeNameColor;
  }
}

class PremiumService {
  PremiumService._();

  static final PremiumService instance = PremiumService._();

  bool isPremium = false;

  final PremiumProfile profile = PremiumProfile();

  DateTime? nameColorChangedAt;

  bool get canChangeNameColor {
    if (!isPremium) return false;

    final changed = nameColorChangedAt;

    if (changed == null) return true;

    return DateTime.now().difference(changed) >=
        const Duration(hours: 24);
  }

  Duration? get nameColorCooldown {
    final changed = nameColorChangedAt;

    if (changed == null || canChangeNameColor) {
      return null;
    }

    final remaining = changed
        .add(const Duration(hours: 24))
        .difference(DateTime.now());

    return remaining.isNegative ? null : remaining;
  }

  bool changeNameColor(Color color) {
    if (!isPremium || !canChangeNameColor) {
      return false;
    }

    profile.nameColor = color;
    nameColorChangedAt = DateTime.now();

    return true;
  }

  // Backward-compatible method used by the existing
  // PremiumCustomizationPage.
  bool setPremiumNameColor(Color color) {
    return changeNameColor(color);
  }

  bool changeDmChatColor(Color color) {
    if (!isPremium) return false;

    profile.dmChatColor = color;

    return true;
  }

  // Backward-compatible method used by the existing
  // PremiumCustomizationPage.
  bool setPremiumDmColor(Color color) {
    return changeDmChatColor(color);
  }

  // Backward-compatible method used by the existing
  // PremiumCustomizationPage.
  void resetPremiumDmColor() {
    if (!isPremium) return;

    profile.dmChatColor = null;
  }

  bool setAvatarShape(String shape) {
    if (!isPremium) return false;

    const allowed = {
      'circle',
      'squircle',
      'rounded',
      'square',
      'diamond',
      'hex',
    };

    if (!allowed.contains(shape)) {
      return false;
    }

    profile.avatarShape = shape;

    return true;
  }

  bool setBadgeStyle(String style) {
    if (!isPremium) return false;

    const allowed = {
      'orbit',
      'halo',
      'spark',
      'pulse',
    };

    if (!allowed.contains(style)) {
      return false;
    }

    profile.badgeStyle = style;

    return true;
  }

  bool setProfileVisitors(bool enabled) {
    if (!isPremium) return false;

    profile.showProfileVisitors = enabled;

    return true;
  }

  bool setCirclePasswordProtection(bool enabled) {
    if (!isPremium) return false;

    profile.circlePasswordProtection = enabled;

    return true;
  }

  bool get canSeeVisitors {
    return isPremium && profile.showProfileVisitors;
  }

  bool get canProtectCircles {
    return isPremium;
  }
}
