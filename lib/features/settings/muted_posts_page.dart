import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_topic.dart';

class MutedPostsPage extends StatefulWidget {
  const MutedPostsPage({super.key});

  @override
  State<MutedPostsPage> createState() => _MutedPostsPageState();
}

class _MutedPostsPageState extends State<MutedPostsPage> {
  final AppRepository repository = AppRepository.instance;

  Future<void> _unmute(CommunityTopic topic) async {
    await repository.unmuteCommunityTopic(topic.id);

    if (!mounted) {
      return;
    }

    setState(() {});

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Post unmuted.')));
  }

  String _preview(String value) {
    final text = value.trim();

    if (text.isEmpty) {
      return 'Voice post';
    }

    if (text.length <= 140) {
      return text;
    }

    return '${text.substring(0, 140).trimRight()}…';
  }

  @override
  Widget build(BuildContext context) {
    final topics = repository.mutedCommunityTopics;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Muted posts')),
      body: topics.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 52,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No muted posts',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Posts you mute will appear here so you can unmute them anytime.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              itemCount: topics.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final topic = topics[index];

                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                    leading: CircleAvatar(
                      child: Icon(
                        topic.voicePath != null
                            ? Icons.mic_none_rounded
                            : Icons.article_outlined,
                      ),
                    ),
                    title: Text(
                      topic.title.trim().isEmpty
                          ? 'Conversation'
                          : topic.title.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(
                        _preview(topic.content),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    trailing: TextButton(
                      onPressed: () => _unmute(topic),
                      child: const Text('Unmute'),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
