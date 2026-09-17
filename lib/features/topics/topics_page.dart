import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/dudie_topic.dart';

class TopicsPage extends StatelessWidget {
  const TopicsPage({
    super.key,
  });

  IconData _iconFor(DudiePostType type) {
    switch (type) {
      case DudiePostType.topic:
        return Icons.forum_rounded;
      case DudiePostType.guideline:
        return Icons.shield_rounded;
      case DudiePostType.announcement:
        return Icons.campaign_rounded;
    }
  }

  String _labelFor(DudiePostType type) {
    switch (type) {
      case DudiePostType.topic:
        return 'Topic';
      case DudiePostType.guideline:
        return 'Guideline';
      case DudiePostType.announcement:
        return 'Announcement';
    }
  }

  @override
  Widget build(BuildContext context) {
    final topics = AppRepository.instance.dudieTopics;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Topics',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: topics.isEmpty
          ? const _EmptyTopics()
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                16,
                28,
              ),
              children: [
                const Text(
                  'Explore conversations',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Browse topics and find something worth talking about.',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                ...topics.map(
                  (topic) => _TopicCard(
                    topic: topic,
                    icon: _iconFor(topic.type),
                    typeLabel: _labelFor(topic.type),
                  ),
                ),
              ],
            ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  final DudieTopic topic;
  final IconData icon;
  final String typeLabel;

  const _TopicCard({
    required this.topic,
    required this.icon,
    required this.typeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                icon,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          topic.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text(
                        typeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    topic.content,
                    style: const TextStyle(
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTopics extends StatelessWidget {
  const _EmptyTopics();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.forum_outlined,
              size: 58,
              color: Theme.of(context)
                  .colorScheme
                  .primary,
            ),
            const SizedBox(height: 16),
            const Text(
              'No topics yet',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Topics and announcements will appear here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
