import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import 'widgets/dudie_profile_header.dart';

class DudiePage extends StatelessWidget {
  const DudiePage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final repository = AppRepository.instance;
    final topics = repository.dudieTopics;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DUDIE 🐥'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const DudieProfileHeader(),

          const SizedBox(height: 20),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'You are viewing the official DUDIVO account. '
                      'Messages and announcements from DUDIE are '
                      'part of the DUDIVO experience.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

          Text(
            'DUDIE Topics',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 10),

          ...topics.map(
            (topic) => Card(
              child: ListTile(
                title: Text(topic.title),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(topic.content),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
