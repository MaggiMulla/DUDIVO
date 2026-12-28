import 'package:firebase_database/firebase_database.dart';

import '../models/voice_room_story.dart';

class VoiceRoomStoryService {
  VoiceRoomStoryService._();

  static final VoiceRoomStoryService instance = VoiceRoomStoryService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference _storiesRef(String voiceRoomId, String userId) {
    return _database.ref('circleStories/$voiceRoomId/$userId/milestones');
  }

  DatabaseReference _privacyRef(String voiceRoomId, String userId) {
    return _database.ref('circleStories/$voiceRoomId/$userId/privacy');
  }

  Future<List<VoiceRoomStoryMilestone>> milestones({
    required String voiceRoomId,
    required String userId,
  }) async {
    final snapshot = await _storiesRef(voiceRoomId, userId).get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <VoiceRoomStoryMilestone>[];
    }

    final raw = Map<dynamic, dynamic>.from(snapshot.value as Map);

    final result = raw.values
        .whereType<Map>()
        .map(
          (item) =>
              VoiceRoomStoryMilestone.fromMap(Map<dynamic, dynamic>.from(item)),
        )
        .toList();

    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return result;
  }

  Future<void> addMilestone({
    required String voiceRoomId,
    required String userId,
    required VoiceRoomStoryMilestoneType type,
    DateTime? createdAt,
  }) async {
    final existing = await milestones(voiceRoomId: voiceRoomId, userId: userId);

    // Prevent duplicate one-time milestones.
    final duplicate = existing.any((item) => item.type == type);

    if (duplicate && type != VoiceRoomStoryMilestoneType.memberAnniversary) {
      return;
    }

    final ref = _storiesRef(voiceRoomId, userId).push();
    final milestone = VoiceRoomStoryMilestone(
      id: ref.key ?? '${type.name}_${DateTime.now().millisecondsSinceEpoch}',
      circleId: voiceRoomId,
      userId: userId,
      type: type,
      createdAt: createdAt ?? DateTime.now(),
    );

    await ref.set(milestone.toMap());
  }

  Future<void> recordFirstDiscovery({
    required String voiceRoomId,
    required String userId,
  }) {
    return addMilestone(
      voiceRoomId: voiceRoomId,
      userId: userId,
      type: VoiceRoomStoryMilestoneType.firstDiscovered,
    );
  }

  Future<void> recordPlaceClaimed({
    required String voiceRoomId,
    required String userId,
    DateTime? claimedAt,
  }) {
    return addMilestone(
      voiceRoomId: voiceRoomId,
      userId: userId,
      type: VoiceRoomStoryMilestoneType.placeClaimed,
      createdAt: claimedAt,
    );
  }

  Future<void> recordFirstHosted({
    required String voiceRoomId,
    required String userId,
  }) {
    return addMilestone(
      voiceRoomId: voiceRoomId,
      userId: userId,
      type: VoiceRoomStoryMilestoneType.firstHosted,
    );
  }

  Future<void> recordBecameVoiceRoomTeam({
    required String voiceRoomId,
    required String userId,
  }) {
    return addMilestone(
      voiceRoomId: voiceRoomId,
      userId: userId,
      type: VoiceRoomStoryMilestoneType.becameCircleTeam,
    );
  }

  Future<bool> isPrivacyGroupVisible({
    required String voiceRoomId,
    required String userId,
    required VoiceRoomStoryPrivacyGroup group,
  }) async {
    final snapshot = await _privacyRef(
      voiceRoomId,
      userId,
    ).child(group.name).get();

    if (!snapshot.exists) {
      return true;
    }

    return snapshot.value != false;
  }

  Future<void> setPrivacyGroupVisible({
    required String voiceRoomId,
    required String userId,
    required VoiceRoomStoryPrivacyGroup group,
    required bool visible,
  }) async {
    await _privacyRef(voiceRoomId, userId).child(group.name).set(visible);
  }

  Future<bool> isPlaceClaimDateVisible({
    required String voiceRoomId,
    required String userId,
  }) {
    return isPrivacyGroupVisible(
      voiceRoomId: voiceRoomId,
      userId: userId,
      group: VoiceRoomStoryPrivacyGroup.relationship,
    );
  }
}
