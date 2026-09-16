import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/services/pulse_service.dart';
import '../../core/models/person.dart';
import '../match/match_page.dart';
import '../rooms/voice_rooms_page.dart';
import '../topics/topics_page.dart';
import '../dudie/dudie_page.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onDiscover;
  final VoidCallback onMessages;
  final VoidCallback onNotifications;
  final VoidCallback onCommunity;

  const HomePage({
    super.key,
    required this.onDiscover,
    required this.onMessages,
    required this.onNotifications,
    required this.onCommunity,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final repository = AppRepository.instance;
  final PulseService _pulse = PulseService.instance;

  StreamSubscription<List<dynamic>>? _pulseSubscription;
  int _pulseUnreadCount = 0;

  @override
  void initState() {
    super.initState();

    _pulseUnreadCount = _pulse.unreadCount;

    _pulseSubscription = _pulse.stream.listen((_) {
      if (!mounted) return;

      setState(() {
        _pulseUnreadCount = _pulse.unreadCount;
      });
    });

    unawaited(_pulse.start());
  }

  @override
  void dispose() {
    _pulseSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (mounted) {
      setState(() {});
    }
  }

  void _openConnect() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const MatchPage()));
  }

  void _openTopic(String topic) {
    _openRooms();
  }

  void _openTopics() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const TopicsPage()));
  }

  void _openDudie() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DudiePage()));
  }

  void _openRooms() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const VoiceRoomsPage()));
  }

  @override
  Widget build(BuildContext context) {
    final account = repository.currentAccount;
    final name = account?.name.trim().isNotEmpty == true
        ? account!.name
        : 'there';

    final people = repository.discoverUsers;

    final activePeople = people
        .where(
          (person) =>
              person.status.toLowerCase() == 'online' ||
              person.status.toLowerCase() == 'available',
        )
        .toList();

    final callPeople = people
        .where((person) => person.availableForCalls)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'DUDIVO',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -.5),
        ),
        actions: [
          Badge(
            isLabelVisible: _pulseUnreadCount > 0,
            label: Text(
              _pulseUnreadCount > 99 ? '99+' : _pulseUnreadCount.toString(),
            ),
            child: IconButton(
              tooltip: 'Pulse',
              onPressed: widget.onNotifications,
              icon: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
          children: [
            _CirclesHomeStrip(onOpenCircles: _openRooms),

            const SizedBox(height: 24),

            Text(
              'Hey, $name 👋',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 5),
            Text(
              'Find someone interesting to talk to.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: .62),
              ),
            ),
            const SizedBox(height: 20),

            _TalkNowCard(
              peopleAvailable: callPeople.length,
              onTap: _openConnect,
            ),

            const SizedBox(height: 18),

            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.explore_rounded,
                    title: 'Circles',
                    subtitle: 'People & interests',
                    onTap: _openRooms,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.forum_rounded,
                    title: 'Community',
                    subtitle: 'Join conversations',
                    onTap: widget.onCommunity,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            _SectionHeader(
              title: 'People active now',
              action: 'See all',
              onTap: _openRooms,
            ),
            const SizedBox(height: 12),

            if (activePeople.isEmpty)
              const _EmptyDiscoveryCard(
                icon: Icons.people_outline_rounded,
                title: 'No one is active right now',
                subtitle: 'Try Discover or Connect to meet someone.',
              )
            else
              SizedBox(
                height: 185,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: activePeople.length.clamp(0, 8),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, index) {
                    return _ActivePersonCard(person: activePeople[index]);
                  },
                ),
              ),

            const SizedBox(height: 28),

            _SectionHeader(
              title: 'What are you into?',
              action: 'All topics',
              onTap: _openTopics,
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                _TopicChip(
                  'Make friends',
                  Icons.people_alt_rounded,
                  onTap: () => _openTopic('Make friends'),
                ),
                _TopicChip(
                  'Music',
                  Icons.music_note_rounded,
                  onTap: () => _openTopic('Music'),
                ),
                _TopicChip(
                  'Gaming',
                  Icons.sports_esports_rounded,
                  onTap: () => _openTopic('Gaming'),
                ),
                _TopicChip(
                  'Movies',
                  Icons.movie_rounded,
                  onTap: () => _openTopic('Movies'),
                ),
                _TopicChip(
                  'Study',
                  Icons.school_rounded,
                  onTap: () => _openTopic('Study'),
                ),
                _TopicChip(
                  'Random talk',
                  Icons.shuffle_rounded,
                  onTap: () => _openTopic('Random talk'),
                ),
              ],
            ),

            const SizedBox(height: 28),

            _SectionHeader(
              title: 'Start exploring',
              action: 'Circles',
              onTap: _openRooms,
            ),
            const SizedBox(height: 12),

            _ExploreBanner(
              icon: Icons.person_search_rounded,
              title: 'Meet people with similar interests',
              subtitle:
                  'Search profiles, browse interests and start a conversation.',
              onTap: _openRooms,
            ),

            const SizedBox(height: 16),

            _ExploreBanner(
              icon: Icons.graphic_eq_rounded,
              title: 'Have a spontaneous conversation',
              subtitle:
                  'Connect can help you find someone available for a voice chat.',
              onTap: _openConnect,
            ),

            const SizedBox(height: 28),

            _SectionHeader(
              title: 'Your chats',
              action: 'Chats',
              onTap: widget.onMessages,
            ),
            const SizedBox(height: 12),

            _ConversationPreview(onTap: widget.onMessages),

            const SizedBox(height: 28),

            _SectionHeader(title: 'DUDIE', action: 'Open', onTap: _openDudie),
            const SizedBox(height: 12),

            _DudieCard(onTap: _openDudie),
          ],
        ),
      ),
    );
  }
}

class _CirclesHomeStrip extends StatelessWidget {
  final VoidCallback onOpenCircles;

  const _CirclesHomeStrip({required this.onOpenCircles});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final circles = [
      ('Late Night', 'Open conversations', Icons.nightlight_round, 12),
      ('Chill Room', 'Just hanging out', Icons.waves_rounded, 8),
      ('Deep Talk', 'Real conversations', Icons.favorite_outline_rounded, 5),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Circles',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
            ),
            TextButton.icon(
              onPressed: onOpenCircles,
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('Explore'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: circles.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Material(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    onTap: onOpenCircles,
                    borderRadius: BorderRadius.circular(22),
                    child: SizedBox(
                      width: 112,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.add_circle_outline_rounded,
                              color: Colors.white,
                              size: 27,
                            ),
                            const Spacer(),
                            const Text(
                              'Explore\nCircles',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }

              final circle = circles[index - 1];

              return Material(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  onTap: onOpenCircles,
                  borderRadius: BorderRadius.circular(22),
                  child: SizedBox(
                    width: 185,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  circle.$3,
                                  color: scheme.primary,
                                  size: 21,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: .10),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${circle.$4} here',
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            circle.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            circle.$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurface.withValues(alpha: .58),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TalkNowCard extends StatelessWidget {
  final int peopleAvailable;
  final VoidCallback onTap;

  const _TalkNowCard({required this.peopleAvailable, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mic_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                  const Spacer(),
                  if (peopleAvailable > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '$peopleAvailable available',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              const Text(
                'Connect',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Meet someone new through a voice conversation.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .84),
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Connect',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: scheme.primary, size: 28),
              const SizedBox(height: 17),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: .55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActivePersonCard extends StatelessWidget {
  final Person person;

  const _ActivePersonCard({required this.person});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 145,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 30,
                    child: Text(
                      person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 1,
                    child: Container(
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).cardColor,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                person.name.isEmpty ? 'Someone' : person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Text(
                person.interests.isNotEmpty
                    ? person.interests.first
                    : 'Available to talk',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {},
                  child: const Text('View'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String action;
  final VoidCallback onTap;

  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
        ),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}

class _TopicChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _TopicChip(this.label, this.icon, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(
        icon,
        size: 17,
        color: Theme.of(context).colorScheme.primary,
      ),
      label: Text(label),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    );
  }
}

class _EmptyDiscoveryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyDiscoveryCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(icon, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExploreBanner extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ExploreBanner({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: .55),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationPreview extends StatelessWidget {
  final VoidCallback onTap;

  const _ConversationPreview({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final conversations = AppRepository.instance.getConversations();

    if (conversations.isEmpty) {
      return _EmptyDiscoveryCard(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No conversations yet',
        subtitle: 'Start talking and your conversations will appear here.',
      );
    }

    final conversation = conversations.first;

    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
        title: Text(
          conversation.personName,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          conversation.lastMessage.isEmpty
              ? 'Start chat'
              : conversation.lastMessage,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _DudieCard extends StatelessWidget {
  final VoidCallback onTap;

  const _DudieCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(19),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: scheme.secondary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.smart_toy_rounded,
                  color: Colors.white,
                  size: 29,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DUDIE',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text('Your DUDIVO companion'),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, size: 17),
            ],
          ),
        ),
      ),
    );
  }
}
