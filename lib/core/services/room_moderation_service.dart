import '../models/voice_room.dart';

class RoomModerationService {
  const RoomModerationService();

  bool canModerateCall(VoiceRoom room, String moderatorId) {
    return room.canModerateCall(moderatorId);
  }

  bool canManageParticipants(VoiceRoom room, String moderatorId) {
    return room.canManageParticipants(moderatorId);
  }

  bool canManageAdmins(VoiceRoom room, String moderatorId) {
    return room.canManageAdmins(moderatorId);
  }

  bool canManageCallMods(VoiceRoom room, String moderatorId) {
    return room.canManageCallMods(moderatorId);
  }

  bool canEndCircle(VoiceRoom room, String moderatorId) {
    return room.canEndCircle(moderatorId);
  }

  bool canRemoveParticipant(VoiceRoom room, String moderatorId) {
    return room.canManageParticipants(moderatorId);
  }

  bool canMuteParticipant(VoiceRoom room, String moderatorId) {
    return room.canModerateCall(moderatorId);
  }

  bool canApproveSpeakRequest(VoiceRoom room, String moderatorId) {
    return room.canModerateCall(moderatorId);
  }

  bool canChangeSpeakerState(VoiceRoom room, String moderatorId) {
    return room.canModerateCall(moderatorId);
  }

  bool canAssignAdmin(VoiceRoom room, String moderatorId) {
    return room.canManageAdmins(moderatorId);
  }

  bool canAssignCallMod(VoiceRoom room, String moderatorId) {
    return room.canManageCallMods(moderatorId);
  }

  bool callModCanRemoveParticipant(VoiceRoom room, String moderatorId) {
    return false;
  }

  bool callModCanEndCircle(VoiceRoom room, String moderatorId) {
    return false;
  }

  bool callModCanManageAdmins(VoiceRoom room, String moderatorId) {
    return false;
  }
}
