import 'dart:io';
import 'package:flutter/material.dart';
import '../data/app_repository.dart';

class DudivoReactionTrigger extends StatelessWidget {
  final Function(String) onReact;
  final bool hasReacted;

  const DudivoReactionTrigger({
    super.key,
    required this.onReact,
    this.hasReacted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onReact('❤️'),
      onLongPress: () {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            contentPadding: EdgeInsets.zero,
            content: DudivoReactionPicker(
              onReact: (emoji) {
                Navigator.pop(context);
                onReact(emoji);
              },
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Icon(
          hasReacted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: hasReacted
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
          size: 20,
        ),
      ),
    );
  }
}

class DudivoReactionPicker extends StatelessWidget {
  final Function(String) onReact;
  const DudivoReactionPicker({super.key, required this.onReact});

  void _showFullPicker(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Reaction'),
        content: TextField(
          controller: controller,
          maxLength: 2,
          decoration: const InputDecoration(hintText: 'Type any emoji here'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                onReact(controller.text.trim());
                Navigator.pop(context);
              }
            },
            child: const Text('React'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final defaultEmojis = ['❤️', '😂', '😮', '😢', '🙏', '🔥'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...defaultEmojis.map(
            (emoji) => InkWell(
              onTap: () => onReact(emoji),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(emoji, style: const TextStyle(fontSize: 22)),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 24,
            color: Colors.grey.withValues(alpha: 0.3),
            margin: const EdgeInsets.symmetric(horizontal: 6),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _showFullPicker(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}

class DudivoReactionListSheet extends StatelessWidget {
  final Map<String, List<String>> reactions;
  const DudivoReactionListSheet({super.key, required this.reactions});

  static void show(BuildContext context, Map<String, List<String>> reactions) {
    if (reactions.isEmpty) return;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => DudivoReactionListSheet(reactions: reactions),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = AppRepository.instance;
    final list = <MapEntry<String, String>>[];

    for (final entry in reactions.entries) {
      for (final userId in entry.value) {
        list.add(MapEntry(entry.key, userId));
      }
    }

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Reactions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, index) {
                final item = list[index];
                final emoji = item.key;
                final userId = item.value;
                final name = repository.getUserName(userId);
                final avatar = repository.getProfileImage(userId);

                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    backgroundImage: avatar != null
                        ? FileImage(File(avatar))
                        : null,
                    child: avatar == null
                        ? Icon(
                            Icons.person,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          )
                        : null,
                  ),
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: Text(emoji, style: const TextStyle(fontSize: 24)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
