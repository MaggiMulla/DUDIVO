import os
import re

# ---------------------------------------------------------
# 1. Update AppRepository to map Feed Reactions
# ---------------------------------------------------------
repo_path = 'lib/core/data/app_repository.dart'
if os.path.exists(repo_path):
    with open(repo_path, 'r') as f:
        repo = f.read()

    new_repo_code = """  int getReactionCount(String topicId, String reaction) {
    return _communityReactions
        .where((item) => item.topicId == topicId && item.reaction == reaction)
        .length;
  }

  Map<String, List<String>> getTopicReactions(String topicId) {
    final map = <String, List<String>>{};
    final reactions = _communityReactions.where((item) => item.topicId == topicId);
    for (final r in reactions) {
      if (map.containsKey(r.reaction)) {
        map[r.reaction]!.add(r.userId);
      } else {
        map[r.reaction] = [r.userId];
      }
    }
    return map;
  }"""

    repo = re.sub(r'int getReactionCount\(String topicId, String reaction\) \{.*?\n\s*\}', new_repo_code, repo, flags=re.DOTALL)
    with open(repo_path, 'w') as f:
        f.write(repo)
    print("✅ AppRepository updated with Topic Reaction mapping.")

# ---------------------------------------------------------
# 2. Rewrite dudivo_reaction_picker.dart (Trigger & List Sheet)
# ---------------------------------------------------------
picker_path = 'lib/core/widgets/dudivo_reaction_picker.dart'
picker_code = """import 'dart:io';
import 'package:flutter/material.dart';
import '../data/app_repository.dart';

class DudivoReactionTrigger extends StatelessWidget {
  final Function(String) onReact;
  final bool hasReacted;

  const DudivoReactionTrigger({super.key, required this.onReact, this.hasReacted = false});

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
          color: hasReacted ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.onSurfaceVariant,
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
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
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
          ...defaultEmojis.map((emoji) => InkWell(
            onTap: () => onReact(emoji),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
          )),
          Container(width: 1, height: 24, color: Colors.grey.withValues(alpha: 0.3), margin: const EdgeInsets.symmetric(horizontal: 6)),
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
            child: Text('Reactions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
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
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    backgroundImage: avatar != null ? FileImage(File(avatar)) : null,
                    child: avatar == null ? Icon(Icons.person, color: Theme.of(context).colorScheme.onSurfaceVariant) : null,
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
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
"""
with open(picker_path, 'w') as f:
    f.write(picker_code)
print("✅ Reaction Picker, Trigger, and Wakie-style List Sheet written.")

# ---------------------------------------------------------
# 3. Rewrite dudivo_reaction_bar.dart (Feed Bar & Pill Bar)
# ---------------------------------------------------------
bar_path = 'lib/core/widgets/dudivo_reaction_bar.dart'
bar_code = """import 'package:flutter/material.dart';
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
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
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
    final validReactions = reactions.entries.where((e) => e.value.isNotEmpty).toList();
    validReactions.sort((a, b) => b.value.length.compareTo(a.value.length));

    if (validReactions.isEmpty) return const SizedBox.shrink();

    final displayReactions = validReactions.take(4).toList();
    final overflowCount = validReactions.length > 4 
        ? validReactions.skip(4).fold<int>(0, (sum, entry) => sum + entry.value.length) 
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
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}
"""
with open(bar_path, 'w') as f:
    f.write(bar_code)
print("✅ Feed Reaction Bar and Pill Bar updated.")

# ---------------------------------------------------------
# 4. Inject into UI Screens
# ---------------------------------------------------------

# HOME PAGE (Feed)
home_path = 'lib/features/home/home_page.dart'
if os.path.exists(home_path):
    with open(home_path, 'r') as f:
        home = f.read()
    
    if 'dudivo_reaction_bar.dart' not in home:
        home = home.replace("import '../../core/widgets/dudivo_reaction_picker.dart';", "import '../../core/widgets/dudivo_reaction_picker.dart';\nimport '../../core/widgets/dudivo_reaction_bar.dart';")

    old_feed_ui = """                  IconButton(
                    icon: const Icon(Icons.add_reaction_outlined, size: 20),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          contentPadding: EdgeInsets.zero,
                          content: DudivoReactionPicker(
                            onReact: (emoji) {
                              onReact(emoji);
                              Navigator.pop(context);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${repository.getReactionCount(topic.id, '❤️')} ❤️',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),"""

    new_feed_ui = """                  DudivoReactionTrigger(
                    hasReacted: repository.getTopicReactions(topic.id).values.any((list) => list.contains(AppRepository.currentUserId)),
                    onReact: onReact,
                  ),
                  const SizedBox(width: 6),
                  DudivoFeedReactionBar(
                    reactions: repository.getTopicReactions(topic.id),
                  ),"""
                  
    home = home.replace(old_feed_ui, new_feed_ui)
    with open(home_path, 'w') as f:
        f.write(home)

# CHAT PAGE (DMs)
chat_path = 'lib/features/chat/chat_page.dart'
if os.path.exists(chat_path):
    with open(chat_path, 'r') as f:
        chat = f.read()
    
    old_chat_ui = """                            IconButton(
                              icon: const Icon(Icons.add_reaction_outlined, size: 16),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    contentPadding: EdgeInsets.zero,
                                    content: DudivoReactionPicker(
                                      onReact: (emoji) {
                                        Navigator.pop(context);
                                        // Trigger backend addition
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),"""
                            
    new_chat_ui = """                            DudivoReactionTrigger(
                              hasReacted: message.reactions.values.any((list) => list.contains(messageService.currentUserId)),
                              onReact: (emoji) {
                                // Trigger backend toggle
                              },
                            ),"""
    chat = chat.replace(old_chat_ui, new_chat_ui)
    with open(chat_path, 'w') as f:
        f.write(chat)

# COMMUNITY TOPIC PAGE (Comments)
topic_path = 'lib/features/community/community_topic_page.dart'
if os.path.exists(topic_path):
    with open(topic_path, 'r') as f:
        topic = f.read()
    
    old_topic_ui = """                                      IconButton(
                                        icon: const Icon(Icons.add_reaction_outlined, size: 18),
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(),
                                        onPressed: () {
                                          showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              contentPadding: EdgeInsets.zero,
                                              content: DudivoReactionPicker(
                                                onReact: (emoji) {
                                                  Navigator.pop(context);
                                                  // Add backend reaction
                                                },
                                              ),
                                            ),
                                          );
                                        },
                                      ),"""
                                      
    new_topic_ui = """                                      DudivoReactionTrigger(
                                        hasReacted: comment.reactions.values.any((list) => list.contains(AppRepository.currentUserId)),
                                        onReact: (emoji) {
                                          // Toggle backend reaction
                                        },
                                      ),"""
    topic = topic.replace(old_topic_ui, new_topic_ui)
    with open(topic_path, 'w') as f:
        f.write(topic)

# VOICE ROOM PAGE (Circles)
room_path = 'lib/features/rooms/voice_room_page.dart'
if os.path.exists(room_path):
    with open(room_path, 'r') as f:
        room = f.read()
    
    old_room_ui = """                      IconButton(
                        tooltip: 'React',
                        iconSize: 20,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              contentPadding: EdgeInsets.zero,
                              content: DudivoReactionPicker(
                                onReact: (emoji) {
                                  Navigator.pop(context);
                                  onReaction(emoji);
                                },
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_reaction_outlined),
                      ),"""
                      
    new_room_ui = """                      DudivoReactionTrigger(
                        hasReacted: message.reactions.values.any((list) => list.contains(AppRepository.currentUserId)),
                        onReact: onReaction,
                      ),"""
    room = room.replace(old_room_ui, new_room_ui)
    with open(room_path, 'w') as f:
        f.write(room)

print("🚀 All UI screens successfully patched with new UX!")
