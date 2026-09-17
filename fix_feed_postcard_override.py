import os
import re

home_path = "lib/features/home/home_page.dart"
if os.path.exists(home_path):
    with open(home_path, "r") as f:
        code = f.read()

    # Ensure the import is at the top
    if "import '../profile/profile_page.dart';" not in code:
        code = "import '../profile/profile_page.dart';\n" + code

    # The pristine class with the clickable PFP restored
    new_class = """class _FeedPostCard extends StatelessWidget {
  final CommunityTopic topic;
  final AppRepository repository;
  final VoidCallback onTap;
  final VoidCallback onTalk;
  final VoidCallback onLike;
  final VoidCallback onMenu;
  final Future<void> Function(String path) onPlayVoice;

  const _FeedPostCard({
    required this.topic,
    required this.repository,
    required this.onTap,
    required this.onTalk,
    required this.onLike,
    required this.onMenu,
    required this.onPlayVoice,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spotlight = topic.isSpotlight;

    final card = Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ProfilePage(profileUserId: topic.creatorId),
                        ),
                      );
                    },
                    child: const CircleAvatar(
                      radius: 21,
                      child: Icon(Icons.person_rounded),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.getUserName(topic.creatorId),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        Text(
                          repository.timeAgo(topic.createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (spotlight)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'DUDIVO Spotlight',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  IconButton(
                    onPressed: onMenu,
                    icon: const Icon(Icons.more_horiz_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (topic.content.isNotEmpty)
                Text(
                  topic.content,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (topic.voicePath != null) ...[
                const SizedBox(height: 12),
                _VoicePlayer(
                  path: topic.voicePath!,
                  onPlay: () => onPlayVoice(topic.voicePath!),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  InkWell(
                    onTap: onLike,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        '♡ ${repository.getReactionCount(topic.id, '❤️')}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                        '· ${repository.getCommentsForTopic(topic.id).length} comments',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const Spacer(),
                  if (repository.canTalkTo(topic.creatorId))
                    FilledButton.tonal(
                      onPressed: onTalk,
                      child: const Text('Talk'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (!spotlight) {
      return card;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .42),
            blurRadius: 22,
            spreadRadius: 2,
          ),
        ],
        border: Border.all(
          color: scheme.primary.withValues(alpha: .75),
          width: 1.5,
        ),
      ),
      child: card,
    );
  }
}"""

    # Replace the existing _FeedPostCard class completely up to the _VoicePlayer class
    code = re.sub(r"class _FeedPostCard extends StatelessWidget \{.*?\}(?=\s*class _VoicePlayer)", new_class + "\n\n", code, flags=re.DOTALL)

    with open(home_path, "w") as f:
        f.write(code)
    print("✅ _FeedPostCard successfully replaced. The PFP is active and the import is consumed.")

