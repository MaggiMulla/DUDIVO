import os

message_path = 'lib/core/models/message.dart'
widget_dir = 'lib/core/widgets'
os.makedirs(widget_dir, exist_ok=True)
bar_path = os.path.join(widget_dir, 'dudivo_reaction_bar.dart')

# 1. Update Message model to support reactions
message_code = """class Message {
  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final DateTime createdAt;
  final Map<String, List<String>> reactions;

  const Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.createdAt,
    this.reactions = const {},
  });

  Message copyWith({
    String? id,
    String? conversationId,
    String? senderId,
    String? text,
    DateTime? createdAt,
    Map<String, List<String>>? reactions,
  }) {
    return Message(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      senderId: senderId ?? this.senderId,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      reactions: reactions ?? this.reactions,
    );
  }
}
"""

with open(message_path, 'w') as f:
    f.write(message_code)

# 2. Create the smart DudivoReactionBar widget
bar_code = """import 'package:flutter/material.dart';
import 'dudivo_reaction_picker.dart';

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
    if (reactions.isEmpty) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;

    // Filter out empty reaction lists and sort by count (descending)
    final validReactions = reactions.entries.where((e) => e.value.isNotEmpty).toList();
    validReactions.sort((a, b) => b.value.length.compareTo(a.value.length));

    if (validReactions.isEmpty) {
      return const SizedBox.shrink();
    }

    final displayReactions = validReactions.take(4).toList();
    final overflowCount = validReactions.length > 4 
        ? validReactions.skip(4).fold<int>(0, (sum, entry) => sum + entry.value.length) 
        : 0;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ...displayReactions.map((entry) {
          final emoji = entry.key;
          final count = entry.value.length;
          final hasReacted = entry.value.contains(currentUserId);

          return InkWell(
            onTap: () => onReact(emoji),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: hasReacted ? scheme.primaryContainer : scheme.surfaceContainerHighest,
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
                      color: hasReacted ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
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
    );
  }
}
"""

with open(bar_path, 'w') as f:
    f.write(bar_code)

print("✅ Data models updated and DudivoReactionBar created!")
