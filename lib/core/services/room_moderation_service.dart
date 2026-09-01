import '../models/voice_room.dart';

class RoomModerationService {
  const RoomModerationService();

  bool canModerateCall(
    VoiceRoom room,
    String moderatorId,
  ) {
    return room.canModerateCall(moderatorId);
  }

  bool canManageParticipants(
    VoiceRoom room,
    String moderatorId,
  ) {
    return room.canManageParticipants(moderatorId);
  }

  bool canManageAdmins(
    VoiceRoom room,
    String moderatorId,
  ) {
    return room.canManageAdmins(moderatorId);
  }

  bool canManageCallMods(
    VoiceRoom room,
    String moderatorId,
  ) {
    return room.canManageCallMods(moderatorId);
  }

  bool canEndCircle(
    VoiceRoom room,
    String moderatorId,
  ) {
    return room.canEndCircle(moderatorId);
  }


  /// Official DUDIVO Circle moderation terminology.
  String moderationRoleLabel(
    VoiceRoomRole role,
  ) {
    switch (role) {
      case VoiceRoomRole.owner:
        return 'Owner';
      case VoiceRoomRole.admin:
        return 'Admin';
      case VoiceRoomRole.callMod:
        return 'Call Mod';
      case VoiceRoomRole.speaker:
        return 'Panel';
      case VoiceRoomRole.listener:
        return 'Listener';
    }
  }

  bool isCallMod(
    VoiceRoom room,
    String userId,
  ) {
    return room.roleFor(userId) == VoiceRoomRole.callMod;
  }

}
