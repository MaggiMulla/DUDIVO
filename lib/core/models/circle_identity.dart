import 'circle_membership.dart';

enum CircleIdentity { visitor, familiar, regular, member, circleTeam }

class CircleIdentityInfo {
  final CircleIdentity identity;
  final String label;
  final String emoji;
  final DateTime? placeClaimedAt;
  final bool isCircleTeam;
  final bool isOwner;
  final bool isAdmin;
  final bool isCallMod;

  const CircleIdentityInfo({
    required this.identity,
    required this.label,
    required this.emoji,
    this.placeClaimedAt,
    this.isCircleTeam = false,
    this.isOwner = false,
    this.isAdmin = false,
    this.isCallMod = false,
  });

  factory CircleIdentityInfo.fromMembership({
    required CircleMembership? membership,
    required bool isOwner,
    required bool isAdmin,
    required bool isCallMod,
  }) {
    // Owner/Admin are permanent Circle authority.
    if (isOwner || isAdmin) {
      return CircleIdentityInfo(
        identity: CircleIdentity.circleTeam,
        label: 'Circle Team',
        emoji: '🛡️',
        placeClaimedAt: membership?.claimedAt,
        isCircleTeam: true,
        isOwner: isOwner,
        isAdmin: isAdmin,
        isCallMod: false,
      );
    }

    // Call Mod is session-only. It is intentionally NOT treated as
    // a permanent Circle Story / Circle Team milestone.
    if (isCallMod) {
      return CircleIdentityInfo(
        identity: CircleIdentity.circleTeam,
        label: 'Call Mod',
        emoji: '🟣',
        placeClaimedAt: membership?.claimedAt,
        isCircleTeam: true,
        isCallMod: true,
      );
    }

    if (membership?.claimedAt != null) {
      return CircleIdentityInfo(
        identity: CircleIdentity.member,
        label: 'Member',
        emoji: '❤️',
        placeClaimedAt: membership!.claimedAt,
      );
    }

    final visits = membership?.visits ?? 0;

    if (visits >= 5) {
      return const CircleIdentityInfo(
        identity: CircleIdentity.regular,
        label: 'Regular',
        emoji: '🪐',
      );
    }

    if (visits >= 2) {
      return const CircleIdentityInfo(
        identity: CircleIdentity.familiar,
        label: 'Familiar',
        emoji: '🫧',
      );
    }

    return const CircleIdentityInfo(
      identity: CircleIdentity.visitor,
      label: 'Visitor',
      emoji: '👀',
    );
  }
}
