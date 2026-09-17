import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';

import 'coins_page.dart';
import 'premium_page.dart';
import 'visitors_page.dart';

class MonetizationPage extends StatelessWidget {
  const MonetizationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'DUDIVO Premium',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.workspace_premium_rounded),
              ),
              title: const Text(
                'Premium',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Unlock premium DUDIVO features.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PremiumPage(),
                  ),
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.visibility_outlined),
              ),
              title: const Text(
                'Profile visitors',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'See who visited your profile with Premium.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const VisitorsPage(
                      userId: AppRepository.currentUserId,
                    ),
                  ),
                );
              },
            ),
          ),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.monetization_on_rounded),
              ),
              title: const Text(
                'Coins',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Use coins for gifts and future premium interactions.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CoinsPage(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
