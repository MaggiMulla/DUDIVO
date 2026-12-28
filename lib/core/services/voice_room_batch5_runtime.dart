import '../models/voice_room_governance.dart';
import '../models/voice_room_identity.dart';
import '../models/voice_room_moderation.dart' as moderation_model;
import 'voice_room_governance_service.dart';
import 'voice_room_moderation_service.dart';
import 'voice_room_story_service.dart';

/// Compatibility/runtime coordinator for Batch 5 Voice Room systems.
///
/// This layer intentionally coordinates existing services rather than
/// duplicating their models or inventing parallel authority enums.
class VoiceRoomBatch5Runtime {
  VoiceRoomBatch5Runtime._();

  static final VoiceRoomBatch5Runtime instance = VoiceRoomBatch5Runtime._();

  final VoiceRoomGovernanceService governance =
      VoiceRoomGovernanceService.instance;

  final VoiceRoomModerationService moderation =
      VoiceRoomModerationService.instance;

  final VoiceRoomStoryService story = VoiceRoomStoryService.instance;

  /// Records the user's first meaningful discovery of a Voice Room.
  Future<void> recordDiscovery({
    required String roomId,
    required String userId,
  }) async {
    await story.recordFirstDiscovery(voiceRoomId: roomId, userId: userId);
  }

  /// Records the explicit "Claim Your Place" story milestone.
  ///
  /// Permanent membership itself remains owned by VoiceRoomService /
  /// VoiceRoomMembership. This runtime only coordinates Batch 5 history.
  Future<void> claimPlace({
    required String roomId,
    required String userId,
  }) async {
    await story.recordPlaceClaimed(voiceRoomId: roomId, userId: userId);
  }

  /// Records the user's first genuine hosted Voice Room session.
  Future<void> recordFirstHostedSession({
    required String roomId,
    required String userId,
  }) async {
    await story.recordFirstHosted(voiceRoomId: roomId, userId: userId);
  }

  /// Records a permanent Voice Room Team milestone.
  ///
  /// Session-only Call Mod must never create this milestone.
  Future<void> recordPermanentVoiceRoomTeamRole({
    required String roomId,
    required String userId,
  }) async {
    await story.recordBecameVoiceRoomTeam(voiceRoomId: roomId, userId: userId);
  }

  /// Clears temporary session roles, including Call Mods.
  ///
  /// Call Mod is session-only and therefore disappears when a session ends.
  Future<void> endSession({required String roomId}) async {
    governance.clearSessionRoles(roomId);
  }

  /// Batch 5 maintenance entry point.
  ///
  /// Persistent moderation logs are cleaned by VoiceRoomModerationService.
  /// Room-specific cleanup happens when a Voice Room ID is known.
  Future<void> runMaintenance() async {
    // No global Firebase room enumeration belongs here.
    // Room-specific log cleanup is triggered by moderation flows/services.
    await Future<void>.value();
  }

  bool canManagePermanentModeration(VoiceRoomAuthority authority) {
    return authority == VoiceRoomAuthority.admin ||
        authority == VoiceRoomAuthority.owner;
  }

  bool canManageLiveSpeakers(VoiceRoomAuthority authority) {
    return authority == VoiceRoomAuthority.callMod ||
        authority == VoiceRoomAuthority.admin ||
        authority == VoiceRoomAuthority.owner;
  }

  bool canEnterVoiceRoom(moderation_model.VoiceRoomModerationStatus state) {
    return state != moderation_model.VoiceRoomModerationStatus.banned;
  }

  bool canRequestPanel({
    required moderation_model.VoiceRoomModerationStatus moderationState,
    required bool explicitlyInvited,
  }) {
    if (moderationState == moderation_model.VoiceRoomModerationStatus.banned) {
      return false;
    }

    if (moderationState == moderation_model.VoiceRoomModerationStatus.revoked) {
      return explicitlyInvited;
    }

    return true;
  }

  Future<moderation_model.VoiceRoomModerationStatus> moderationStatus({
    required String roomId,
    required String userId,
  }) {
    return moderation.statusFor(roomId: roomId, userId: userId);
  }

  /// Returns a simple Voice Room identity from existing membership data.
  ///
  /// Identity display remains primarily owned by VoiceRoomService and
  /// VoiceRoomIdentityInfo.
  VoiceRoomIdentity identityFor({
    required bool isMember,
    required bool isVoiceRoomTeam,
    required int visits,
    required bool hasInteraction,
  }) {
    if (isVoiceRoomTeam) return VoiceRoomIdentity.circleTeam;
    if (isMember) return VoiceRoomIdentity.member;
    if (visits >= 3 || hasInteraction) return VoiceRoomIdentity.regular;
    if (visits >= 2) return VoiceRoomIdentity.familiar;
    return VoiceRoomIdentity.visitor;
  }
}
