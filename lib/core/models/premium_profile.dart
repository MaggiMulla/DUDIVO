import 'package:flutter/material.dart';

class PremiumProfile {
  final bool isPremium;
  final Color nameColor;
  final DateTime? nameColorChangedAt;
  final Color dmChatColor;
  final String badgeStyle;
  final String avatarShape;
  final String profileBackgroundStyle;
  final bool showProfileVisitors;
  final bool circlePasswordProtection;

  const PremiumProfile({
    this.isPremium = false,
    this.nameColor = Colors.black,
    this.nameColorChangedAt,
    this.dmChatColor = const Color(0xFF6750A4),
    this.badgeStyle = 'orbit',
    this.avatarShape = 'squircle',
    this.profileBackgroundStyle = 'aurora',
    this.showProfileVisitors = false,
    this.circlePasswordProtection = false,
  });

  bool get canChangeNameColor {
    if (!isPremium) return false;
    final changed = nameColorChangedAt;
    if (changed == null) return true;
    return DateTime.now().difference(changed).inHours >= 24;
  }

  Duration? get nameColorCooldown {
    final changed = nameColorChangedAt;
    if (changed == null || canChangeNameColor) return null;

    final next = changed.add(const Duration(hours: 24));
    final remaining = next.difference(DateTime.now());

    if (remaining.isNegative) return null;
    return remaining;
  }

  PremiumProfile copyWith({
    bool? isPremium,
    Color? nameColor,
    DateTime? nameColorChangedAt,
    Color? dmChatColor,
    String? badgeStyle,
    String? avatarShape,
    String? profileBackgroundStyle,
    bool? showProfileVisitors,
    bool? circlePasswordProtection,
  }) {
    return PremiumProfile(
      isPremium: isPremium ?? this.isPremium,
      nameColor: nameColor ?? this.nameColor,
      nameColorChangedAt: nameColorChangedAt ?? this.nameColorChangedAt,
      dmChatColor: dmChatColor ?? this.dmChatColor,
      badgeStyle: badgeStyle ?? this.badgeStyle,
      avatarShape: avatarShape ?? this.avatarShape,
      profileBackgroundStyle:
          profileBackgroundStyle ?? this.profileBackgroundStyle,
      showProfileVisitors: showProfileVisitors ?? this.showProfileVisitors,
      circlePasswordProtection:
          circlePasswordProtection ?? this.circlePasswordProtection,
    );
  }
}
