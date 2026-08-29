class GiftService {
  static final List<GiftRecord> _sent = [];

  static List<GiftRecord> get sent =>
      List.unmodifiable(_sent);

  static bool send({
    required String senderId,
    required String receiverId,
    required String giftName,
    required int coinCost,
  }) {
    if (senderId == receiverId || coinCost <= 0) {
      return false;
    }

    _sent.add(
      GiftRecord(
        senderId: senderId,
        receiverId: receiverId,
        giftName: giftName,
        coinCost: coinCost,
        createdAt: DateTime.now(),
      ),
    );

    return true;
  }
}

class GiftRecord {
  final String senderId;
  final String receiverId;
  final String giftName;
  final int coinCost;
  final DateTime createdAt;

  const GiftRecord({
    required this.senderId,
    required this.receiverId,
    required this.giftName,
    required this.coinCost,
    required this.createdAt,
  });
}
