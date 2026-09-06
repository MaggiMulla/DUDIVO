import 'gift_catalog_service.dart';
import '../models/pulse_item.dart';
import 'profile_service.dart';
import 'pulse_service.dart';

/// Handles DUDIVO gift delivery.
///
/// Gift sending remains lightweight/local-first, while recipient activity
/// is routed through Pulse so gifts become part of the unified activity feed.
class GiftService {
  static final List<GiftRecord> _sent = <GiftRecord>[];

  static List<GiftRecord> get sent => List.unmodifiable(_sent);

  /// Sends a gift and creates recipient Pulse activity.
  ///
  /// Returns false only when the request itself is invalid.
  /// Pulse persistence is intentionally best-effort through PulseService,
  /// so temporary Firebase failures do not incorrectly charge/refund users.
  static Future<bool> send({
    required String senderId,
    required String receiverId,
    required String giftName,
    required int coinCost,
    String? giftId,
    String? giftEmoji,
  }) async {
    final normalizedSender = senderId.trim();
    final normalizedReceiver = receiverId.trim();
    final normalizedGiftName = giftName.trim();

    if (normalizedSender.isEmpty ||
        normalizedReceiver.isEmpty ||
        normalizedSender == normalizedReceiver ||
        normalizedGiftName.isEmpty ||
        coinCost <= 0) {
      return false;
    }

    final resolvedGift = GiftCatalogService.findByName(normalizedGiftName);

    final record = GiftRecord(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      senderId: normalizedSender,
      receiverId: normalizedReceiver,
      giftId: giftId?.trim().isNotEmpty == true
          ? giftId!.trim()
          : resolvedGift?.id ?? _giftIdFromName(normalizedGiftName),
      giftName: normalizedGiftName,
      giftEmoji: giftEmoji?.trim().isNotEmpty == true
          ? giftEmoji!.trim()
          : resolvedGift?.emoji ?? '🎁',
      coinCost: coinCost,
      createdAt: DateTime.now(),
    );

    _sent.add(record);

    String? senderName;

    try {
      final senderProfile = await ProfileService.instance.getProfile(
        normalizedSender,
      );

      senderName = senderProfile?.displayName.trim();
    } catch (_) {
      // Sender identity enrichment is optional.
    }

    senderName ??= 'Someone';

    try {
      await PulseService.instance.addForUser(
        userId: normalizedReceiver,
        type: PulseType.social,
        title: '$record.giftEmoji Gift received',
        message: '$senderName sent you a $record.giftName.',
        actorId: normalizedSender,
        actorName: senderName,
        targetId: normalizedSender,
        data: <String, dynamic>{
          'action': 'gift',
          'giftId': record.giftId,
          'giftName': record.giftName,
          'giftEmoji': record.giftEmoji,
          'coinCost': record.coinCost,
          'giftRecordId': record.id,
        },
        dedupeKey:
            'gift:$normalizedSender:$normalizedReceiver:$record.giftId:$record.createdAt.microsecondsSinceEpoch',
        dedupeDuration: const Duration(seconds: 30),
      );
    } catch (_) {
      // Gift activity delivery must never break the completed gift transaction.
    }

    return true;
  }

  static String _giftIdFromName(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }
}

class GiftRecord {
  final String id;

  final String senderId;
  final String receiverId;

  final String giftId;
  final String giftName;
  final String giftEmoji;

  final int coinCost;
  final DateTime createdAt;

  const GiftRecord({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.giftId,
    required this.giftName,
    required this.giftEmoji,
    required this.coinCost,
    required this.createdAt,
  });

  GiftRecord copyWith({
    String? id,
    String? senderId,
    String? receiverId,
    String? giftId,
    String? giftName,
    String? giftEmoji,
    int? coinCost,
    DateTime? createdAt,
  }) {
    return GiftRecord(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      giftId: giftId ?? this.giftId,
      giftName: giftName ?? this.giftName,
      giftEmoji: giftEmoji ?? this.giftEmoji,
      coinCost: coinCost ?? this.coinCost,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'senderId': senderId,
      'receiverId': receiverId,
      'giftId': giftId,
      'giftName': giftName,
      'giftEmoji': giftEmoji,
      'coinCost': coinCost,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }
}
