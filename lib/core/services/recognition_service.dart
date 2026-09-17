import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/pulse_item.dart';
import 'pulse_service.dart';

/// Central recognition layer for DUDIVO.
///
/// Recognition events are recipient-targeted and persisted independently
/// from Pulse so future UI features can build dedicated compliment,
/// mention and achievement histories without changing notification logic.
class RecognitionService {
  RecognitionService._();

  static final RecognitionService instance = RecognitionService._();

  final FirebaseDatabase _database = FirebaseDatabase.instance;

  /// Sends a compliment to another user.
  ///
  /// A Pulse event is created for the recipient and the recognition event
  /// is also stored under the recipient's recognition history.
  Future<void> sendCompliment({
    required String recipientId,
    required String compliment,
    String? actorId,
    String? actorName,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) async {
    final recipient = recipientId.trim();
    final message = compliment.trim();

    if (recipient.isEmpty || message.isEmpty) {
      return;
    }

    final actor = actorId?.trim().isNotEmpty == true
        ? actorId!.trim()
        : FirebaseAuth.instance.currentUser?.uid;

    final resolvedActorName = actorName?.trim().isNotEmpty == true
        ? actorName!.trim()
        : _currentDisplayName();

    final now = DateTime.now();
    final dedupeKey = 'compliment:${actor ?? 'system'}:$recipient:$message';

    await PulseService.instance.addForUser(
      userId: recipient,
      type: PulseType.social,
      title: 'You received a compliment',
      message: resolvedActorName == null || resolvedActorName.isEmpty
          ? message
          : '$resolvedActorName: $message',
      actorId: actor,
      actorName: resolvedActorName,
      targetId: targetId,
      data: <String, dynamic>{
        'action': 'compliment',
        'recognitionType': 'compliment',
        ...data,
      },
      dedupeKey: dedupeKey,
      dedupeDuration: const Duration(minutes: 30),
    );

    await _persistRecognition(
      recipientId: recipient,
      type: 'compliment',
      actorId: actor,
      actorName: resolvedActorName,
      message: message,
      targetId: targetId,
      data: data,
      createdAt: now,
    );
  }

  /// Sends a mention notification to another user.
  Future<void> sendMention({
    required String recipientId,
    required String context,
    String? actorId,
    String? actorName,
    String? roomId,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) async {
    final recipient = recipientId.trim();
    final message = context.trim();

    if (recipient.isEmpty || message.isEmpty) {
      return;
    }

    final actor = actorId?.trim().isNotEmpty == true
        ? actorId!.trim()
        : FirebaseAuth.instance.currentUser?.uid;

    final resolvedActorName = actorName?.trim().isNotEmpty == true
        ? actorName!.trim()
        : _currentDisplayName();

    final now = DateTime.now();
    final dedupeKey = 'mention:${actor ?? 'system'}:$recipient:$roomId:$targetId:$message';

    await PulseService.instance.addForUser(
      userId: recipient,
      type: PulseType.social,
      title: 'You were mentioned',
      message: resolvedActorName == null || resolvedActorName.isEmpty
          ? message
          : '$resolvedActorName mentioned you: $message',
      actorId: actor,
      actorName: resolvedActorName,
      roomId: roomId,
      targetId: targetId,
      data: <String, dynamic>{
        'action': 'mention',
        'recognitionType': 'mention',
        ...data,
      },
      dedupeKey: dedupeKey,
      dedupeDuration: const Duration(minutes: 10),
    );

    await _persistRecognition(
      recipientId: recipient,
      type: 'mention',
      actorId: actor,
      actorName: resolvedActorName,
      message: message,
      roomId: roomId,
      targetId: targetId,
      data: data,
      createdAt: now,
    );
  }

  /// Announces a badge or achievement awarded to a user.
  ///
  /// This intentionally uses [PulseType.achievement] so the Pulse UI can
  /// visually distinguish recognition from normal social activity.
  Future<void> announceBadgeAward({
    required String recipientId,
    required String badgeName,
    String? description,
    String? actorId,
    String? actorName,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) async {
    final recipient = recipientId.trim();
    final badge = badgeName.trim();

    if (recipient.isEmpty || badge.isEmpty) {
      return;
    }

    final actor = actorId?.trim().isNotEmpty == true
        ? actorId!.trim()
        : FirebaseAuth.instance.currentUser?.uid;

    final resolvedActorName = actorName?.trim().isNotEmpty == true
        ? actorName!.trim()
        : _currentDisplayName();

    final cleanDescription = description?.trim() ?? '';

    final now = DateTime.now();
    final dedupeKey = 'badge:$recipient:$badge';

    await PulseService.instance.addForUser(
      userId: recipient,
      type: PulseType.achievement,
      title: 'Badge unlocked: $badge',
      message: cleanDescription.isEmpty
          ? 'You earned the $badge badge.'
          : cleanDescription,
      actorId: actor,
      actorName: resolvedActorName,
      targetId: targetId,
      data: <String, dynamic>{
        'action': 'badge_awarded',
        'recognitionType': 'badge',
        'badgeName': badge,
        ...data,
      },
      dedupeKey: dedupeKey,
      dedupeDuration: const Duration(hours: 24),
    );

    await _persistRecognition(
      recipientId: recipient,
      type: 'badge',
      actorId: actor,
      actorName: resolvedActorName,
      message: cleanDescription.isEmpty
          ? 'Unlocked $badge'
          : cleanDescription,
      targetId: targetId,
      data: <String, dynamic>{
        'badgeName': badge,
        ...data,
      },
      createdAt: now,
    );
  }

  /// Generic achievement helper for future recognition systems.
  Future<void> announceAchievement({
    required String recipientId,
    required String title,
    required String message,
    String? actorId,
    String? actorName,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) async {
    final recipient = recipientId.trim();
    final cleanTitle = title.trim();
    final cleanMessage = message.trim();

    if (recipient.isEmpty ||
        cleanTitle.isEmpty ||
        cleanMessage.isEmpty) {
      return;
    }

    final actor = actorId?.trim().isNotEmpty == true
        ? actorId!.trim()
        : FirebaseAuth.instance.currentUser?.uid;

    final resolvedActorName = actorName?.trim().isNotEmpty == true
        ? actorName!.trim()
        : _currentDisplayName();

    final now = DateTime.now();
    final dedupeKey =
        'achievement:$recipient:$cleanTitle:$cleanMessage';

    await PulseService.instance.addForUser(
      userId: recipient,
      type: PulseType.achievement,
      title: cleanTitle,
      message: cleanMessage,
      actorId: actor,
      actorName: resolvedActorName,
      targetId: targetId,
      data: <String, dynamic>{
        'action': 'achievement',
        'recognitionType': 'achievement',
        ...data,
      },
      dedupeKey: dedupeKey,
      dedupeDuration: const Duration(hours: 6),
    );

    await _persistRecognition(
      recipientId: recipient,
      type: 'achievement',
      actorId: actor,
      actorName: resolvedActorName,
      message: cleanMessage,
      targetId: targetId,
      data: <String, dynamic>{
        'title': cleanTitle,
        ...data,
      },
      createdAt: now,
    );
  }

  Future<void> _persistRecognition({
    required String recipientId,
    required String type,
    required DateTime createdAt,
    String? actorId,
    String? actorName,
    String? message,
    String? roomId,
    String? targetId,
    Map<String, dynamic> data = const <String, dynamic>{},
  }) async {
    try {
      final ref = _database.ref('recognition/$recipientId').push();

      await ref.set(<String, dynamic>{
        'recipientId': recipientId,
        'type': type,
        'actorId': actorId,
        'actorName': actorName,
        'message': message,
        'roomId': roomId,
        'targetId': targetId,
        'data': data,
        'createdAt': createdAt.millisecondsSinceEpoch,
      });
    } catch (_) {
      // Recognition persistence is best-effort.
      // Pulse delivery should remain independent and responsive.
    }
  }

  String? _currentDisplayName() {
    final name = FirebaseAuth.instance.currentUser?.displayName?.trim();

    if (name == null || name.isEmpty) {
      return null;
    }

    return name;
  }
}
