class GiftCatalogService {
  static const List<GiftItem> items = [
    GiftItem(
      id: 'heart',
      name: 'Heart',
      coinCost: 10,
    ),
    GiftItem(
      id: 'star',
      name: 'Star',
      coinCost: 25,
    ),
    GiftItem(
      id: 'crown',
      name: 'Crown',
      coinCost: 50,
    ),
    GiftItem(
      id: 'spark',
      name: 'Spark',
      coinCost: 100,
    ),
  ];

  static GiftItem? find(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }

    return null;
  }
}

class GiftItem {
  final String id;
  final String name;
  final int coinCost;

  const GiftItem({
    required this.id,
    required this.name,
    required this.coinCost,
  });
}
