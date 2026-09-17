import re

with open('lib/features/home/home_page.dart', 'r') as f:
    home = f.read()

feed_post_card = """class _FeedPostCard extends StatelessWidget {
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
              AuthorIdentity(
                userId: topic.creatorId,
                builder: (context, profile) {
                  final name = profile?.displayName ?? repository.getUserName(topic.creatorId);
                  return Row(
                    children: [
                      IdentityAvatar(
                        profileImagePath: profile?.profileImagePath,
                        fallbackName: name,
                        radius: 21,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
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
                  );
                },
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
                  IconButton(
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
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '· ${repository.getCommentsForTopic(topic.id).length} comments',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                    ),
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
}
"""

home = re.sub(r'class _FeedPostCard extends StatelessWidget \{.*?(?=class _VoicePlayer extends StatelessWidget \{)', feed_post_card, home, flags=re.DOTALL)

with open('lib/features/home/home_page.dart', 'w') as f:
    f.write(home)

print("Feed Reactions successfully linked.")
