import 'voice_room_membership.dart';

enum VoiceRoomIdentity { visitor, familiar, regular, member, circleTeam }

class VoiceRoomIdentityInfo {
  final VoiceRoomIdentity identity;
  final String label;
  final String emoji;
  final DateTime? placeClaimedAt;
  final bool isVoiceRoomTeam;
  final bool isOwner;
  final bool isAdmin;
  final bool isCallMod;

  const VoiceRoomIdentityInfo({
    required this.identity,
    required this.label,
    required this.emoji,
    this.placeClaimedAt,
    this.isVoiceRoomTeam = false,
    this.isOwner = false,
    this.isAdmin = false,
    this.isCallMod = false,
  });

  factory VoiceRoomIdentityInfo.fromMembership({
    required VoiceRoomMembership? membership,
    required bool isOwner,
    required bool isAdmin,
    required bool isCallMod,
  }) {
    // Owner/Admin are permanent Voice Room authority.
    if (isOwner || isAdmin) {
      return VoiceRoomIdentityInfo(
        identity: VoiceRoomIdentity.circleTeam,
        label: 'Voice Room Team',
        emoji: '🛡️',
        placeClaimedAt: membership?.claimedAt,
        isVoiceRoomTeam: true,
        isOwner: isOwner,
        isAdmin: isAdmin,
        isCallMod: false,
      );
    }

    // Call Mod is session-only. It is intentionally NOT treated as
    // a permanent Voice Room Story / Voice Room Team milestone.
    if (isCallMod) {
      return VoiceRoomIdentityInfo(
        identity: VoiceRoomIdentity.circleTeam,
        label: 'Call Mod',
        emoji: '🟣',
        placeClaimedAt: membership?.claimedAt,
        isVoiceRoomTeam: true,
        isCallMod: true,
      );
    }

    if (membership?.claimedAt != null) {
      return VoiceRoomIdentityInfo(
        identity: VoiceRoomIdentity.member,
        label: 'Member',
        emoji: '❤️',
        placeClaimedAt: membership!.claimedAt,
      );
    }

    final visits = membership?.visits ?? 0;

    if (visits >= 5) {
      return const VoiceRoomIdentityInfo(
        identity: VoiceRoomIdentity.regular,
        label: 'Regular',
        emoji: '🪐',
      );
    }

    if (visits >= 2) {
      return const VoiceRoomIdentityInfo(
        identity: VoiceRoomIdentity.familiar,
        label: 'Familiar',
        emoji: '🫧',
      );
    }

    return const VoiceRoomIdentityInfo(
      identity: VoiceRoomIdentity.visitor,
      label: 'Visitor',
      emoji: '👀',
    );
  }
}
