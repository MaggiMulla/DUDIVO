import 'package:flutter/material.dart';
import 'dudivo_reaction_picker.dart';

class DudivoFeedReactionBar extends StatelessWidget {
  final Map<String, List<String>> reactions;

  const DudivoFeedReactionBar({super.key, required this.reactions});

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();

    final valid = reactions.entries.where((e) => e.value.isNotEmpty).toList();
    valid.sort((a, b) => b.value.length.compareTo(a.value.length));
    if (valid.isEmpty) return const SizedBox.shrink();

    final topEmojis = valid.take(3).map((e) => e.key).join('');
    final totalCount = valid.fold<int>(0, (sum, e) => sum + e.value.length);

    return GestureDetector(
      onTap: () => DudivoReactionListSheet.show(context, reactions),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(
            context,
          ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          '$topEmojis +$totalCount',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class DudivoReactionBar extends StatelessWidget {
  final Map<String, List<String>> reactions;
  final String currentUserId;
  final Function(String) onReact;

  const DudivoReactionBar({
    super.key,
    required this.reactions,
    required this.currentUserId,
    required this.onReact,
  });

  @override
  Widget build(BuildContext context) {
    if (reactions.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final validReactions = reactions.entries
        .where((e) => e.value.isNotEmpty)
        .toList();
    validReactions.sort((a, b) => b.value.length.compareTo(a.value.length));

    if (validReactions.isEmpty) return const SizedBox.shrink();

    final displayReactions = validReactions.take(4).toList();
    final overflowCount = validReactions.length > 4
        ? validReactions
              .skip(4)
              .fold<int>(0, (sum, entry) => sum + entry.value.length)
        : 0;

    return GestureDetector(
      onTap: () => DudivoReactionListSheet.show(context, reactions),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          ...displayReactions.map((entry) {
            final emoji = entry.key;
            final count = entry.value.length;
            final hasReacted = entry.value.contains(currentUserId);

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: hasReacted
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasReacted ? scheme.primary : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: hasReacted
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            );
          }),
          if (overflowCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '+$overflowCount',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
