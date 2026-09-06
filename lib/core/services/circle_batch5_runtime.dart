import '../models/circle_governance.dart';
import '../models/circle_identity.dart';
import '../models/circle_moderation.dart' as moderation_model;
import 'circle_governance_service.dart';
import 'circle_moderation_service.dart';
import 'circle_story_service.dart';

/// Compatibility/runtime coordinator for Batch 5 Circle systems.
///
/// This layer intentionally coordinates existing services rather than
/// duplicating their models or inventing parallel authority enums.
class CircleBatch5Runtime {
  CircleBatch5Runtime._();

  static final CircleBatch5Runtime instance = CircleBatch5Runtime._();

  final CircleGovernanceService governance = CircleGovernanceService.instance;

  final CircleModerationService moderation = CircleModerationService.instance;

  final CircleStoryService story = CircleStoryService.instance;

  /// Records the user's first meaningful discovery of a Circle.
  Future<void> recordDiscovery({
    required String roomId,
    required String userId,
  }) async {
    await story.recordFirstDiscovery(circleId: roomId, userId: userId);
  }

  /// Records the explicit "Claim Your Place" story milestone.
  ///
  /// Permanent membership itself remains owned by VoiceRoomService /
  /// CircleMembership. This runtime only coordinates Batch 5 history.
  Future<void> claimPlace({
    required String roomId,
    required String userId,
  }) async {
    await story.recordPlaceClaimed(circleId: roomId, userId: userId);
  }

  /// Records the user's first genuine hosted Circle session.
  Future<void> recordFirstHostedSession({
    required String roomId,
    required String userId,
  }) async {
    await story.recordFirstHosted(circleId: roomId, userId: userId);
  }

  /// Records a permanent Circle Team milestone.
  ///
  /// Session-only Call Mod must never create this milestone.
  Future<void> recordPermanentCircleTeamRole({
    required String roomId,
    required String userId,
  }) async {
    await story.recordBecameCircleTeam(circleId: roomId, userId: userId);
  }

  /// Clears temporary session roles, including Call Mods.
  ///
  /// Call Mod is session-only and therefore disappears when a session ends.
  Future<void> endSession({required String roomId}) async {
    governance.clearSessionRoles(roomId);
  }

  /// Batch 5 maintenance entry point.
  ///
  /// Persistent moderation logs are cleaned by CircleModerationService.
  /// Room-specific cleanup happens when a Circle ID is known.
  Future<void> runMaintenance() async {
    // No global Firebase room enumeration belongs here.
    // Room-specific log cleanup is triggered by moderation flows/services.
    await Future<void>.value();
  }

  bool canManagePermanentModeration(CircleAuthority authority) {
    return authority == CircleAuthority.admin ||
        authority == CircleAuthority.owner;
  }

  bool canManageLiveSpeakers(CircleAuthority authority) {
    return authority == CircleAuthority.callMod ||
        authority == CircleAuthority.admin ||
        authority == CircleAuthority.owner;
  }

  bool canEnterCircle(moderation_model.CircleModerationStatus state) {
    return state != moderation_model.CircleModerationStatus.banned;
  }

  bool canRequestPanel({
    required moderation_model.CircleModerationStatus moderationState,
    required bool explicitlyInvited,
  }) {
    if (moderationState == moderation_model.CircleModerationStatus.banned) {
      return false;
    }

    if (moderationState == moderation_model.CircleModerationStatus.revoked) {
      return explicitlyInvited;
    }

    return true;
  }

  Future<moderation_model.CircleModerationStatus> moderationStatus({
    required String roomId,
    required String userId,
  }) {
    return moderation.statusFor(roomId: roomId, userId: userId);
  }

  /// Returns a simple Circle identity from existing membership data.
  ///
  /// Identity display remains primarily owned by VoiceRoomService and
  /// CircleIdentityInfo.
  CircleIdentity identityFor({
    required bool isMember,
    required bool isCircleTeam,
    required int visits,
    required bool hasInteraction,
  }) {
    if (isCircleTeam) return CircleIdentity.circleTeam;
    if (isMember) return CircleIdentity.member;
    if (visits >= 3 || hasInteraction) return CircleIdentity.regular;
    if (visits >= 2) return CircleIdentity.familiar;
    return CircleIdentity.visitor;
  }
}
