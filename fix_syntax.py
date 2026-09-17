import re
import os

print("Applying syntax fixes...")

# 1. Fix home_page.dart
home_path = 'lib/features/home/home_page.dart'
try:
    with open(home_path, 'r') as f:
        home = f.read()
    
    # Replace the InkWell Heart icon with the new Reactions components
    pattern = r"InkWell\(\s*onTap:\s*onLike,[\s\S]*?fontWeight\.w700\),\s*\),\s*\),\s*\),"
    
    new_ui = """IconButton(
                    tooltip: 'React',
                    onPressed: () {
                      showDudivoReactionPicker(
                        context,
                        onReact: (emoji) async {
                          await repository.toggleCommunityReaction(topicId: topic.id, reaction: emoji);
                        },
                      );
                    },
                    icon: const Icon(Icons.add_reaction_outlined, size: 20),
                  ),
                  const SizedBox(width: 4),
                  DudivoReactionPills(
                    reactions: repository.getTopicReactions(topic.id),
                    currentUserId: AppRepository.currentUserId,
                    onReact: (emoji) async {
                      await repository.toggleCommunityReaction(topicId: topic.id, reaction: emoji);
                    },
                  ),"""
    home = re.sub(pattern, new_ui, home)
    with open(home_path, 'w') as f:
        f.write(home)
    print("Fixed home_page.dart reactions.")
except Exception as e:
    print(f"Error home_page: {e}")

# 2. Fix voice_room_page.dart (Cleanly replacing the broken Chat Message UI)
room_path = 'lib/features/rooms/voice_room_page.dart'
try:
    with open(room_path, 'r') as f:
        room = f.read()
        
    chat_message_class = """class _ChatMessage extends StatelessWidget {
  final VoiceRoomChatMessage message;
  final bool mine;
  final ValueChanged<String> onReaction;

  const _ChatMessage({
    required this.message,
    required this.mine,
    required this.onReaction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 17,
            child: Text(
              message.userName.isEmpty ? '?' : message.userName[0].toUpperCase(),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: DefaultTextStyle.of(context).style,
                      children: [
                        TextSpan(
                          text: '${message.userName}  ',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: message.text),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (message.reactions.isNotEmpty)
                    DudivoReactionPills(
                      reactions: message.reactions,
                      currentUserId: AppRepository.currentUserId,
                      onReact: onReaction,
                    ),
                  const SizedBox(height: 3),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'React',
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        showDudivoReactionPicker(
                          context,
                          onReact: onReaction,
                        );
                      },
                      icon: const Icon(Icons.add_reaction_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
"""
    
    # Safely replace the class definition
    room = re.sub(r'class _ChatMessage extends StatelessWidget \{.*?(?=class _BottomControls)', chat_message_class, room, flags=re.DOTALL)
    
    with open(room_path, 'w') as f:
        f.write(room)
    print("Fixed voice_room_page.dart syntax and reactions.")
except Exception as e:
    print(f"Error voice_room_page: {e}")

