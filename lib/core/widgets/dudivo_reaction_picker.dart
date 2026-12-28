import 'dart:io';
import 'package:flutter/material.dart';
import '../data/app_repository.dart';

class DudivoReactionTrigger extends StatelessWidget {
  final Function(String) onReact;
  final bool hasReacted;
  final String? selectedReaction;

  const DudivoReactionTrigger({
    super.key,
    required this.onReact,
    this.hasReacted = false,
    this.selectedReaction,
  });

  Future<void> _openPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => DudivoReactionPicker(
        selectedReaction: selectedReaction,
        onReact: (emoji) => Navigator.of(sheetContext).pop(emoji),
      ),
    );

    if (selected != null && selected.isNotEmpty && context.mounted) {
      onReact(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const label = 'React';

    return GestureDetector(
      onTap: () => onReact(selectedReaction ?? '❤️'),
      onLongPress: () => _openPicker(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: hasReacted
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest.withValues(alpha: .65),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: hasReacted
                ? scheme.primary.withValues(alpha: .45)
                : scheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selectedReaction == null
                  ? Icons.emoji_emotions_outlined
                  : Icons.check_circle_rounded,
              size: 17,
              color: hasReacted ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            const Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 3),
            Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class DudivoReactionPicker extends StatelessWidget {
  final Function(String) onReact;
  final String? selectedReaction;

  const DudivoReactionPicker({
    super.key,
    required this.onReact,
    this.selectedReaction,
  });

  static const _reactions = [
    '❤️',
    '😂',
    '👍',
    '🔥',
    '🎉',
    '😍',
    '👏',
    '🤔',
    '😮',
    '😢',
    '😡',
    '🤝',
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose a reaction',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 5),
              Text(
                'Tap the same reaction again to remove it.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _reactions.map((emoji) {
                  final selected = selectedReaction == emoji;
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onReact(emoji),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHighest.withValues(
                                alpha: .55,
                              ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 25)),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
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
