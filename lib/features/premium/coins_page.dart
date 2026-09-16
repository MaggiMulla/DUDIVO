import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/services/coin_service.dart';

class CoinsPage extends StatefulWidget {
  const CoinsPage({super.key});

  @override
  State<CoinsPage> createState() => _CoinsPageState();
}

class _CoinsPageState extends State<CoinsPage> {
  void _addCoins(int amount) {
    if (!kDebugMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Coin purchases will be enabled after store billing is configured.',
          ),
        ),
      );
      return;
    }

    CoinService.add(amount);
    setState(() {});

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$amount test coins added.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Coins',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.monetization_on_rounded, size: 52),
                  const SizedBox(height: 10),
                  const Text(
                    'Your balance',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${CoinService.balance} coins',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Coin packages',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _PackageTile(coins: 100, onTap: () => _addCoins(100)),
          _PackageTile(coins: 500, onTap: () => _addCoins(500)),
          _PackageTile(coins: 1200, onTap: () => _addCoins(1200)),
          const SizedBox(height: 12),
          Text(
            kDebugMode
                ? 'Development mode: these buttons add test coins locally.'
                : 'Coin purchases require Google Play billing configuration '
                      'before they can be enabled in a production release.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PackageTile extends StatelessWidget {
  final int coins;
  final VoidCallback onTap;

  const _PackageTile({required this.coins, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.monetization_on_rounded)),
        title: Text(
          '$coins coins',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        trailing: FilledButton(onPressed: onTap, child: const Text('Add')),
      ),
    );
  }
}
