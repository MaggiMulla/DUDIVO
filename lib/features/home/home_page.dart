
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_topic.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/pulse_service.dart';
import '../../core/services/voice_note_service.dart';
import '../chat/chat_page.dart';
import '../community/community_topic_page.dart';
import '../dudie/dudie_page.dart';
import '../rooms/voice_room_page.dart';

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
  final VoiceNoteService _voice = VoiceNoteService.instance;

  StreamSubscription<List<dynamic>>? _pulseSubscription;
  StreamSubscription<List<VoiceRoom>>? _roomsSubscription;

  int _pulseUnreadCount = 0;
  int _tab = 0;
  List<VoiceRoom> _rooms = const [];

  bool get _isPremium {
    final profile = repository.currentProfile;
    if (profile?.premium == true) return true;

    try {
      return PremiumAccessService.instance.hasPremium(
        AppRepository.currentUserId,
      );
    } catch (_) {
      return false;
    }
  }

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

    _rooms = repository.liveRoomsSnapshot;

    _roomsSubscription = repository.voiceRoomsStream.listen((rooms) {
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
      });
    });

    unawaited(_pulse.start());
    unawaited(repository.startVoiceRooms());
  }

  @override
  void dispose() {
    _pulseSubscription?.cancel();
    _roomsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await repository.refreshCommunityFeed();
    await Future<void>.delayed(
      const Duration(milliseconds: 150),
    );

    if (mounted) {
      setState(() {
        _rooms = repository.liveRoomsSnapshot;
      });
    }
  }

  void _openDudie() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const DudiePage(),
      ),
    );
  }

  Future<void> _openTalk(String userId) async {
    if (!repository.canTalkTo(userId)) return;

    final person = repository.personForUserId(userId);

    if (person == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Messaging with this person is not available yet.',
          ),
        ),
      );
      return;
    }

    final conversation = repository.createConversation(person);

    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatPage(
          conversationId: conversation.id,
          title: person.name,
        ),
      ),
    );
  }

  void _openTopic(CommunityTopic topic) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommunityTopicPage(topic: topic),
      ),
    );
  }

  void _openCircle(VoiceRoom room) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(
          roomId: room.id,
          title: room.title,
          subtitle: room.description,
        ),
      ),
    );
  }

  Future<void> _createPost() async {
    final textController = TextEditingController();
    String? voicePath;
    bool recording = false;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> toggleRecording() async {
              if (!_isPremium) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Voice-note posting is a Premium feature.',
                    ),
                  ),
                );
                return;
              }

              try {
                if (!recording) {
                  await _voice.startRecording();
                  setSheetState(() {
                    recording = true;
                  });
                } else {
                  final path = await _voice.stopRecording();

                  setSheetState(() {
                    recording = false;
                    voicePath = path;
                  });
                }
              } catch (e) {
                setSheetState(() {
                  recording = false;
                });

                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Voice note unavailable: $e',
                    ),
                  ),
                );
              }
            }

            Future<void> post() async {
              if (saving) return;

              final content = textController.text.trim();

              if (content.isEmpty && voicePath == null) {
                return;
              }

              setSheetState(() {
                saving = true;
              });

              await repository.createCommunityTopic(
                title: content.isEmpty
                    ? 'Voice conversation'
                    : 'Conversation',
                content: content,
                voicePath: voicePath,
              );

              if (sheetContext.mounted) {
                Navigator.of(sheetContext).pop();
              }

              if (mounted) {
                setState(() {});
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Start a conversation',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textController,
                    autofocus: true,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText:
                          'What would you like to talk about?',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            saving ? null : toggleRecording,
                        icon: Icon(
                          recording
                              ? Icons.stop_rounded
                              : Icons.mic_none_rounded,
                        ),
                        label: Text(
                          recording
                              ? 'Stop'
                              : 'Voice note',
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (voicePath != null)
                        const Expanded(
                          child: Text(
                            'Voice note ready. Everyone can listen.',
                            maxLines: 2,
                          ),
                        )
                      else
                        const Spacer(),
                      FilledButton(
                        onPressed: saving ? null : post,
                        child: const Text('Post'),
                      ),
                    ],
                  ),
                  if (!_isPremium)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Premium is required to post voice notes. Text posts are free.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );

    textController.dispose();
  }

  Future<void> _toggleLike(CommunityTopic topic) async {
    await repository.toggleCommunityReaction(
      topicId: topic.id,
      reaction: '❤️',
    );

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _promotePost(CommunityTopic topic) async {
    const cost = 50;

    final success = await repository.promoteCommunityTopic(
      topicId: topic.id,
      cost: cost,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'DUDIVO Spotlight is now active.'
              : 'You need $cost DUDIVO Coins to promote this post.',
        ),
      ),
    );

    setState(() {});
  }

  Future<void> _promoteCircle(VoiceRoom room) async {
    const cost = 50;

    final success = await repository.promoteCircle(
      roomId: room.id,
      cost: cost,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'DUDIVO Spotlight is now active for this Circle.'
              : 'You need $cost DUDIVO Coins to promote this Circle.',
        ),
      ),
    );

    setState(() {});
  }

  void _postMenu(CommunityTopic topic) {
    final own = topic.creatorId == repository.currentAccount?.id;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: own
                ? [
                    _menuTile(
                      Icons.link_rounded,
                      'Copy post link',
                      () => Navigator.pop(sheetContext),
                    ),
                    _menuTile(
                      Icons.edit_rounded,
                      'Edit post',
                      () {
                        Navigator.pop(sheetContext);
                        _editPost(topic);
                      },
                    ),
                    _menuTile(
                      Icons.delete_outline_rounded,
                      'Delete post',
                      () {
                        Navigator.pop(sheetContext);
                        _deletePost(topic);
                      },
                    ),
                    _menuTile(
                      Icons.auto_awesome_rounded,
                      'Promote',
                      () {
                        Navigator.pop(sheetContext);
                        _promotePost(topic);
                      },
                    ),
                    _menuTile(
                      Icons.content_copy_rounded,
                      'Copy text',
                      () => Navigator.pop(sheetContext),
                    ),
                  ]
                : [
                    _menuTile(
                      Icons.flag_outlined,
                      'Report post',
                      () => Navigator.pop(sheetContext),
                    ),
                    _menuTile(
                      Icons.block_rounded,
                      'Block user',
                      () => Navigator.pop(sheetContext),
                    ),
                    _menuTile(
                      Icons.auto_awesome_rounded,
                      'Promote',
                      () {
                        Navigator.pop(sheetContext);
                        _promotePost(topic);
                      },
                    ),
                    _menuTile(
                      Icons.remove_circle_outline_rounded,
                      'Not interested',
                      () => Navigator.pop(sheetContext),
                    ),
                    _menuTile(
                      Icons.link_rounded,
                      'Copy post link',
                      () => Navigator.pop(sheetContext),
                    ),
                    _menuTile(
                      Icons.person_outline_rounded,
                      'Copy user profile link',
                      () => Navigator.pop(sheetContext),
                    ),
                  ],
          ),
        );
      },
    );
  }

  ListTile _menuTile(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      onTap: onTap,
    );
  }

  Future<void> _editPost(CommunityTopic topic) async {
    final controller = TextEditingController(
      text: topic.content,
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Edit post'),
          content: TextField(
            controller: controller,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Update your conversation...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await repository.updateCommunityTopic(
                  topicId: topic.id,
                  title: topic.title,
                  content: controller.text,
                );

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }

                if (mounted) {
                  setState(() {});
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    controller.dispose();
  }

  Future<void> _deletePost(CommunityTopic topic) async {
    await repository.deleteCommunityTopic(topic.id);

    if (mounted) {
      setState(() {});
    }
  }

  Widget _buildFeed() {
    final topics = repository.communityTopics;

    if (topics.isEmpty) {
      return _emptyFeed();
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      itemCount: topics.length + 1,
      separatorBuilder: (_, _) =>
          const SizedBox(height: 12),
      itemBuilder: (_, index) {
        if (index == topics.length) {
          return _DudieCard(onTap: _openDudie);
        }

        return _FeedPostCard(
          topic: topics[index],
          repository: repository,
          onTap: () => _openTopic(topics[index]),
          onTalk: () => _openTalk(topics[index].creatorId),
          onLike: () => _toggleLike(topics[index]),
          onMenu: () => _postMenu(topics[index]),
          onPlayVoice: (path) => _voice.play(path),
        );
      },
    );
  }

  Widget _emptyFeed() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Theme.of(context)
                  .colorScheme
                  .outlineVariant
                  .withValues(alpha: .5),
            ),
          ),
          child: const Column(
            children: [
              Icon(
                Icons.forum_outlined,
                size: 38,
              ),
              SizedBox(height: 12),
              Text(
                'Nothing here yet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Start a conversation and give someone something interesting to respond to.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _DudieCard(onTap: _openDudie),
      ],
    );
  }

  Widget _buildCircles() {
    final rooms = _rooms;

    if (rooms.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              children: [
                Icon(Icons.graphic_eq_rounded, size: 38),
                SizedBox(height: 12),
                Text(
                  'No live Circles right now',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Come back soon or start a Circle from the Circles section.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      itemCount: rooms.length,
      separatorBuilder: (_, _) =>
          const SizedBox(height: 12),
      itemBuilder: (_, index) {
        final room = rooms[index];
        final spotlight =
            repository.isCircleSpotlighted(room.id);

        return _CircleFeedCard(
          room: room,
          spotlight: spotlight,
          onOpen: () => _openCircle(room),
          onPromote: () => _promoteCircle(room),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'DUDIVO',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: -.5,
          ),
        ),
        actions: [
          Badge(
            isLabelVisible: _pulseUnreadCount > 0,
            label: Text(
              _pulseUnreadCount > 99
                  ? '99+'
                  : _pulseUnreadCount.toString(),
            ),
            child: IconButton(
              tooltip: 'Pulse',
              onPressed: widget.onNotifications,
              icon: const Icon(
                Icons.notifications_none_rounded,
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Column(
          children: [
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: _createPost,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 20,
                          child: Icon(
                            Icons.person_outline_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Start a conversation...',
                            style: TextStyle(
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.edit_outlined,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest
                      .withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _HomeTab(
                        label: 'Feed',
                        selected: _tab == 0,
                        onTap: () {
                          setState(() {
                            _tab = 0;
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: _HomeTab(
                        label: 'Circles',
                        selected: _tab == 1,
                        onTap: () {
                          setState(() {
                            _tab = 1;
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? _buildFeed()
                  : _buildCircles(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chats',
          ),
          NavigationDestination(
            icon: Icon(Icons.call_outlined),
            selectedIcon: Icon(Icons.call_rounded),
            label: 'Calls',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome_rounded),
            label: 'Pulse',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
        onDestinationSelected: (index) {
          switch (index) {
            case 0:
              break;
            case 1:
              widget.onMessages();
              break;
            case 2:
              widget.onDiscover();
              break;
            case 3:
              widget.onNotifications();
              break;
            case 4:
              widget.onCommunity();
              break;
          }
        },
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HomeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: selected
          ? scheme.surface
          : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight:
                  selected ? FontWeight.w900 : FontWeight.w600,
              color: selected
                  ? scheme.onSurface
                  : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedPostCard extends StatelessWidget {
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
                  const CircleAvatar(
                    radius: 21,
                    child: Icon(Icons.person_rounded),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          repository.getUserName(
                            topic.creatorId,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          repository.timeAgo(
                            topic.createdAt,
                          ),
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
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                    ),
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
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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

class _VoicePlayer extends StatelessWidget {
  final String path;
  final VoidCallback onPlay;

  const _VoicePlayer({
    required this.path,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onPlay,
            icon: const Icon(Icons.play_arrow_rounded),
          ),
          const Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Voice note',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Everyone can listen',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.graphic_eq_rounded),
        ],
      ),
    );
  }
}

class _CircleFeedCard extends StatelessWidget {
  final VoiceRoom room;
  final bool spotlight;
  final VoidCallback onOpen;
  final VoidCallback onPromote;

  const _CircleFeedCard({
    required this.room,
    required this.spotlight,
    required this.onOpen,
    required this.onPromote,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final card = Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.graphic_eq_rounded,
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.hostName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          'Circle · ${_timeAgo(room.createdAt)}',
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
                      child: Text(
                        'DUDIVO Spotlight',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  IconButton(
                    onPressed: onPromote,
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                room.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (room.description.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  room.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (spotlight) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.mic_rounded,
                      size: 17,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${room.speakerCount} speaking',
                    ),
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.people_alt_outlined,
                      size: 17,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${room.participantCount} in Circle',
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: onOpen,
                      child: const Text('Join'),
                    ),
                  ],
                ),
              ],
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

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);

    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}

class _DudieCard extends StatelessWidget {
  final VoidCallback onTap;

  const _DudieCard({
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.secondaryContainer,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: const Padding(
          padding: EdgeInsets.all(15),
          child: Row(
            children: [
              CircleAvatar(
                child: Text('🐥'),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DUDIE',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Your DUDIVO companion',
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
