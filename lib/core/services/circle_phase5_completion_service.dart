import 'circle_batch5_runtime.dart';
import 'circle_batch6_safety_runtime.dart';
import 'circle_governance_service.dart';
import 'circle_moderation_service.dart';
import 'circle_story_service.dart';
import 'firebase_voice_room_service.dart';
import 'voice_room_service.dart';

/// Final Phase 5 integration registry.
///
/// This class intentionally does not duplicate room, Firebase, moderation,
/// governance, story, or session-safety logic. Those systems already exist
/// independently. It provides one explicit runtime entry point confirming
/// that the complete Circle stack is available together.
class CirclePhase5CompletionService {
  CirclePhase5CompletionService._();

  static final CirclePhase5CompletionService instance =
      CirclePhase5CompletionService._();

  bool _started = false;

  bool get isStarted => _started;

  VoiceRoomService get rooms => VoiceRoomService.instance;

  FirebaseVoiceRoomService get firebaseRooms =>
      FirebaseVoiceRoomService.instance;

  CircleGovernanceService get governance => CircleGovernanceService.instance;

  CircleModerationService get moderation => CircleModerationService.instance;

  CircleStoryService get stories => CircleStoryService.instance;

  CircleBatch5Runtime get lifecycle => CircleBatch5Runtime.instance;

  CircleBatch6SafetyRuntime get sessionSafety =>
      CircleBatch6SafetyRuntime.instance;

  /// Starts the persistent room layer exactly once.
  ///
  /// Existing service-level idempotency remains authoritative.
  Future<void> start() async {
    if (_started) {
      return;
    }

    await rooms.start();
    _started = true;
  }

  /// Runs lightweight maintenance for the current Circle runtime.
  ///
  /// Room-specific moderation cleanup remains owned by the moderation layer,
  /// because cleanupExpiredLogs requires an explicit roomId.
  Future<void> runMaintenance() async {
    await lifecycle.runMaintenance();
  }

  /// Clears live-session safety state after a room has ended.
  void endSession(String roomId) {
    if (roomId.trim().isEmpty) {
      return;
    }

    sessionSafety.endSession(roomId: roomId);
    lifecycle.endSession(roomId: roomId);
  }

  /// Explicit lifecycle reset hook for application shutdown/testing.
  void resetRuntimeState() {
    _started = false;
  }
}
