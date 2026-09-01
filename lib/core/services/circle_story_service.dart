import 'package:firebase_database/firebase_database.dart';

import '../models/circle_story.dart';

class CircleStoryService {
  CircleStoryService._();

  static final CircleStoryService instance = CircleStoryService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  DatabaseReference _storiesRef(String circleId, String userId) {
    return _database.ref('circleStories/$circleId/$userId/milestones');
  }

  DatabaseReference _privacyRef(String circleId, String userId) {
    return _database.ref('circleStories/$circleId/$userId/privacy');
  }

  Future<List<CircleStoryMilestone>> milestones({
    required String circleId,
    required String userId,
  }) async {
    final snapshot = await _storiesRef(circleId, userId).get();

    if (!snapshot.exists || snapshot.value is! Map) {
      return const <CircleStoryMilestone>[];
    }

    final raw = Map<dynamic, dynamic>.from(snapshot.value as Map);

    final result = raw.values
        .whereType<Map>()
        .map(
          (item) =>
              CircleStoryMilestone.fromMap(Map<dynamic, dynamic>.from(item)),
        )
        .toList();

    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    return result;
  }

  Future<void> addMilestone({
    required String circleId,
    required String userId,
    required CircleStoryMilestoneType type,
    DateTime? createdAt,
  }) async {
    final existing = await milestones(circleId: circleId, userId: userId);

    // Prevent duplicate one-time milestones.
    final duplicate = existing.any((item) => item.type == type);

    if (duplicate && type != CircleStoryMilestoneType.memberAnniversary) {
      return;
    }

    final ref = _storiesRef(circleId, userId).push();
    final milestone = CircleStoryMilestone(
      id: ref.key ?? '${type.name}_${DateTime.now().millisecondsSinceEpoch}',
      circleId: circleId,
      userId: userId,
      type: type,
      createdAt: createdAt ?? DateTime.now(),
    );

    await ref.set(milestone.toMap());
  }

  Future<void> recordFirstDiscovery({
    required String circleId,
    required String userId,
  }) {
    return addMilestone(
      circleId: circleId,
      userId: userId,
      type: CircleStoryMilestoneType.firstDiscovered,
    );
  }

  Future<void> recordPlaceClaimed({
    required String circleId,
    required String userId,
    DateTime? claimedAt,
  }) {
    return addMilestone(
      circleId: circleId,
      userId: userId,
      type: CircleStoryMilestoneType.placeClaimed,
      createdAt: claimedAt,
    );
  }

  Future<void> recordFirstHosted({
    required String circleId,
    required String userId,
  }) {
    return addMilestone(
      circleId: circleId,
      userId: userId,
      type: CircleStoryMilestoneType.firstHosted,
    );
  }

  Future<void> recordBecameCircleTeam({
    required String circleId,
    required String userId,
  }) {
    return addMilestone(
      circleId: circleId,
      userId: userId,
      type: CircleStoryMilestoneType.becameCircleTeam,
    );
  }

  Future<bool> isPrivacyGroupVisible({
    required String circleId,
    required String userId,
    required CircleStoryPrivacyGroup group,
  }) async {
    final snapshot = await _privacyRef(
      circleId,
      userId,
    ).child(group.name).get();

    if (!snapshot.exists) {
      return true;
    }

    return snapshot.value != false;
  }

  Future<void> setPrivacyGroupVisible({
    required String circleId,
    required String userId,
    required CircleStoryPrivacyGroup group,
    required bool visible,
  }) async {
    await _privacyRef(circleId, userId).child(group.name).set(visible);
  }

  Future<bool> isPlaceClaimDateVisible({
    required String circleId,
    required String userId,
  }) {
    return isPrivacyGroupVisible(
      circleId: circleId,
      userId: userId,
      group: CircleStoryPrivacyGroup.relationship,
    );
  }
}
