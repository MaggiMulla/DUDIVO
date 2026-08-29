import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';

import '../../core/services/coin_service.dart';
import '../../core/services/gift_service.dart';

class GiftsPage extends StatefulWidget {
  final String receiverId;

  const GiftsPage({
    super.key,
    required this.receiverId,
  });

  @override
  State<GiftsPage> createState() => _GiftsPageState();
}

class _GiftsPageState extends State<GiftsPage> {
  static const gifts = [
    ('Heart', 10, Icons.favorite_rounded),
    ('Star', 25, Icons.star_rounded),
    ('Crown', 50, Icons.workspace_premium_rounded),
  ];

  void _send(
    String name,
    int cost,
  ) {
    if (!CoinService.spend(cost)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not enough coins.'),
        ),
      );
      return;
    }

    final sent = GiftService.send(
      senderId: AppRepository.currentUserId,
      receiverId: widget.receiverId,
      giftName: name,
      coinCost: cost,
    );

    if (!sent) {
      CoinService.add(cost);
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$name gift sent for $cost coins.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Send a gift',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Balance: ${CoinService.balance} coins',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          for (final gift in gifts)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Icon(gift.$3),
                ),
                title: Text(
                  gift.$1,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                subtitle: Text('${gift.$2} coins'),
                trailing: FilledButton(
                  onPressed: () => _send(gift.$1, gift.$2),
                  child: const Text('Send'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
