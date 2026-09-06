import '../models/user_badge.dart';
import 'recognition_service.dart';

/// Controls premium badge availability and routes badge achievements
/// into the user's DUDIVO Pulse feed.
class PremiumBadgeService {
  static bool _enabled = false;

  static bool get enabled => _enabled;

  static void enable() {
    _enabled = true;
  }

  static void disable() {
    _enabled = false;
  }

  /// Sends recognition activity when a badge is awarded.
  ///
  /// Badge delivery is centralized through RecognitionService so the
  /// notification UI does not need to know how badges are generated.
  static Future<void> announceBadgeRecognition({
    required String userId,
    required String badgeName,
    String? description,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) {
    return RecognitionService.instance.announceBadgeAward(
      recipientId: userId,
      badgeName: badgeName,
      description: description,
      targetId: targetId,
      data: data,
    );
  }

  /// Announces an existing [UserBadge] model as a Pulse achievement.
  ///
  /// This is the preferred integration point for future badge-awarding
  /// flows because it preserves the badge's existing identity and reason.
  static Future<void> announceUserBadge(UserBadge badge) {
    return announceBadgeRecognition(
      userId: badge.userId,
      badgeName: badge.badgeName,
      description: badge.reason,
      targetId: badge.id,
      data: <String, dynamic>{
        'badgeId': badge.id,
        'receivedAt': badge.receivedAt.millisecondsSinceEpoch,
      },
    );
  }

  /// Sends a general achievement recognition event.
  static Future<void> announceAchievementRecognition({
    required String userId,
    required String title,
    required String message,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) {
    return RecognitionService.instance.announceAchievement(
      recipientId: userId,
      title: title,
      message: message,
      targetId: targetId,
      data: data,
    );
  }
}
