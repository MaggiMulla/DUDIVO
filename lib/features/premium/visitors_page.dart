import 'package:flutter/material.dart';

import '../../core/services/premium_service.dart';
import '../../core/services/visitor_service.dart';

class VisitorsPage extends StatelessWidget {
  final String userId;

  const VisitorsPage({
    super.key,
    required this.userId,
  });

  @override
  Widget build(BuildContext context) {
    if (!PremiumService.instance.isPremium) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(
            'Profile visitors',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(28),
            child: Text(
              'Profile visitors are available with DUDIVO Premium.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final visitors = VisitorService.visitorsFor(userId);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Profile visitors',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: visitors.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'No profile visitors yet.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: visitors.length,
              itemBuilder: (context, index) {
                final visitorId = visitors[index];

                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline_rounded),
                    ),
                    title: Text(visitorId),
                    subtitle: const Text('Visited your profile'),
                  ),
                );
              },
            ),
    );
  }
}
