class GiftCatalogService {
  static const List<GiftItem> items = [
    GiftItem(id: 'heart', name: 'Heart', emoji: '❤️', coinCost: 10),
    GiftItem(id: 'star', name: 'Star', emoji: '⭐', coinCost: 25),
    GiftItem(id: 'crown', name: 'Crown', emoji: '👑', coinCost: 50),
    GiftItem(id: 'spark', name: 'Spark', emoji: '✨', coinCost: 100),
  ];

  static GiftItem? find(String id) {
    final normalized = id.trim();

    for (final item in items) {
      if (item.id == normalized) {
        return item;
      }
    }

    return null;
  }

  static GiftItem? findByName(String name) {
    final normalized = name.trim().toLowerCase();

    for (final item in items) {
      if (item.name.toLowerCase() == normalized) {
        return item;
      }
    }

    return null;
  }
}

class GiftItem {
  final String id;
  final String name;
  final String emoji;
  final int coinCost;

  const GiftItem({
    required this.id,
    required this.name,
    required this.emoji,
    required this.coinCost,
  });
}
