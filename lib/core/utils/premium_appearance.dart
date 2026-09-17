import 'package:flutter/material.dart';

import '../services/premium_state_service.dart';

/// Shared Premium visual helpers.
class PremiumAppearance {
  PremiumAppearance._();

  static BorderRadius avatarBorderRadius(
    PremiumAvatarShape shape,
  ) {
    switch (shape) {
      case PremiumAvatarShape.circle:
        return BorderRadius.circular(999);
      case PremiumAvatarShape.rounded:
        return BorderRadius.circular(18);
      case PremiumAvatarShape.squircle:
        return BorderRadius.circular(28);
      case PremiumAvatarShape.hexagon:
        // Flutter's standard widgets do not expose a native hexagon radius.
        // A strongly rounded shape provides a safe fallback without requiring
        // an additional clipping dependency.
        return BorderRadius.circular(36);
    }
  }

  static IconData badgeIcon(PremiumBadgeStyle style) {
    switch (style) {
      case PremiumBadgeStyle.none:
        return Icons.verified_outlined;
      case PremiumBadgeStyle.orbit:
        return Icons.auto_awesome;
      case PremiumBadgeStyle.crown:
        return Icons.workspace_premium;
      case PremiumBadgeStyle.diamond:
        return Icons.diamond_outlined;
      case PremiumBadgeStyle.founder:
        return Icons.military_tech;
    }
  }

  static Color badgeColor(PremiumBadgeStyle style) {
    switch (style) {
      case PremiumBadgeStyle.none:
        return Colors.grey;
      case PremiumBadgeStyle.orbit:
        return const Color(0xFF6750A4);
      case PremiumBadgeStyle.crown:
        return const Color(0xFFFFA000);
      case PremiumBadgeStyle.diamond:
        return const Color(0xFF00A6A6);
      case PremiumBadgeStyle.founder:
        return const Color(0xFF8E24AA);
    }
  }

  static String labelForBadge(PremiumBadgeStyle style) {
    switch (style) {
      case PremiumBadgeStyle.none:
        return 'None';
      case PremiumBadgeStyle.orbit:
        return 'Orbit';
      case PremiumBadgeStyle.crown:
        return 'Crown';
      case PremiumBadgeStyle.diamond:
        return 'Diamond';
      case PremiumBadgeStyle.founder:
        return 'Founder';
    }
  }

  static String labelForAvatarShape(PremiumAvatarShape shape) {
    switch (shape) {
      case PremiumAvatarShape.circle:
        return 'Circle';
      case PremiumAvatarShape.rounded:
        return 'Rounded';
      case PremiumAvatarShape.squircle:
        return 'Squircle';
      case PremiumAvatarShape.hexagon:
        return 'Hexagon';
    }
  }
}
