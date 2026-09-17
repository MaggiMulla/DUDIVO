import 'dart:async';

import 'package:flutter/material.dart';
import '../community/widgets/author_identity.dart';

import '../../core/data/app_repository.dart';
import '../../core/services/voice_room_service.dart';
import '../../core/models/community_topic.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/pulse_service.dart';
import '../../core/services/voice_note_service.dart';
import '../chat/chat_page.dart';
import '../community/community_topic_page.dart';
import '../dudie/dudie_page.dart';
import '../rooms/voice_room_page.dart';
import '../../core/widgets/reaction_components.dart';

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
  final VoiceRoomService _circles = VoiceRoomService.instance;

  StreamSubscription<List<dynamic>>? _pulseSubscription;

  int _pulseUnreadCount = 0;
  int _tab = 0;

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

    unawaited(_pulse.start());
    unawaited(repository.startVoiceRooms());
  }

  @override
  void dispose() {
    _pulseSubscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    await repository.refreshCommunityFeed();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    if (mounted) {
      setState(() {});
    }
  }

  void _openDudie() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DudiePage()));
  }

  Future<void> _openTalk(String userId) async {
    if (!repository.canTalkTo(userId)) return;

    final person = repository.personForUserId(userId);

    if (person == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Messaging with this person is not available yet.'),
        ),
      );
      return;
    }

    final conversation = repository.createConversation(person);

    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ChatPage(conversationId: conversation.id, title: person.name),
      ),
    );
  }

  void _openTopic(CommunityTopic topic) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => CommunityTopicPage(topic: topic)));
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
                    content: Text('Voice-note posting is a Premium feature.'),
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
                  SnackBar(content: Text('Voice note unavailable: $e')),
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
                title: content.isEmpty ? 'Voice conversation' : 'Conversation',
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
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textController,
                    autofocus: true,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      hintText: 'What would you like to talk about?',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: saving ? null : toggleRecording,
                        icon: Icon(
                          recording
                              ? Icons.stop_rounded
                              : Icons.mic_none_rounded,
                        ),
                        label: Text(recording ? 'Stop' : 'Voice note'),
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
    await repository.toggleCommunityReaction(topicId: topic.id, reaction: '❤️');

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

    final success = await repository.promoteCircle(roomId: room.id, cost: cost);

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
    final own = topic.creatorId == AppRepository.currentUserId;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: own
                ? [
                    _menuTile(Icons.edit_rounded, 'Edit Post', () {
                      Navigator.pop(sheetContext);
                      _editPost(topic);
                    }),
                    _menuTile(Icons.delete_outline_rounded, 'Delete post', () {
                      Navigator.pop(sheetContext);
                      _deletePost(topic);
                    }),
                    const Divider(height: 1),
                    _menuTile(Icons.auto_awesome_rounded, 'Promote', () {
                      Navigator.pop(sheetContext);
                      _promotePost(topic);
                    }),
                    _menuTile(Icons.link_rounded, 'Copy post link', () {
                      Navigator.pop(sheetContext);
                    }),
                    _menuTile(
                      Icons.person_outline_rounded,
                      'Copy user profile link',
                      () {
                        Navigator.pop(sheetContext);
                      },
                    ),
                    _menuTile(Icons.content_copy_rounded, 'Copy text', () {
                      Navigator.pop(sheetContext);
                    }),
                    _menuTile(Icons.volume_off_outlined, 'Mute post', () async {
                      Navigator.pop(sheetContext);
                      await repository.addMutedCommunityPost(topic.id);
                      if (mounted) {
                        setState(() {});
                      }
                    }),
                    _menuTile(
                      Icons.comment_outlined,
                      'Set comment restriction',
                      () {
                        Navigator.pop(sheetContext);
                        _showCommentRestrictionSheet(topic);
                      },
                    ),
                  ]
                : [
                    _menuTile(Icons.link_rounded, 'Copy post link', () {
                      Navigator.pop(sheetContext);
                    }),
                    _menuTile(
                      Icons.person_outline_rounded,
                      'Copy user profile link',
                      () {
                        Navigator.pop(sheetContext);
                      },
                    ),
                    _menuTile(Icons.content_copy_rounded, 'Copy text', () {
                      Navigator.pop(sheetContext);
                    }),
                    const Divider(height: 1),
                    _menuTile(Icons.auto_awesome_rounded, 'Promote', () {
                      Navigator.pop(sheetContext);
                      _promotePost(topic);
                    }),
                    _menuTile(Icons.volume_off_outlined, 'Mute post', () async {
                      Navigator.pop(sheetContext);
                      await repository.addMutedCommunityPost(topic.id);
                      if (mounted) {
                        setState(() {});
                      }
                    }),
                    _menuTile(Icons.person_off_outlined, 'Mute user', () async {
                      Navigator.pop(sheetContext);
                      await repository.addMutedUser(topic.creatorId);
                      if (mounted) {
                        setState(() {});
                      }
                    }),
                    _menuTile(
                      Icons.remove_circle_outline_rounded,
                      'Not interested',
                      () {
                        Navigator.pop(sheetContext);
                      },
                    ),
                    const Divider(height: 1),
                    _menuTile(Icons.flag_outlined, 'Report post', () {
                      Navigator.pop(sheetContext);
                    }),
                    _menuTile(Icons.block_rounded, 'Block user', () {
                      Navigator.pop(sheetContext);
                    }),
                  ],
          ),
        );
      },
    );
  }

  void _showCommentRestrictionSheet(CommunityTopic topic) {
    final current = repository.getCommunityCommentRestriction(topic.id);

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Set comment restriction',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              _restrictionTile(sheetContext, topic, 'Everyone', current),
              _restrictionTile(sheetContext, topic, 'Friends', current),
              _restrictionTile(sheetContext, topic, 'No one', current),
            ],
          ),
        );
      },
    );
  }

  ListTile _restrictionTile(
    BuildContext sheetContext,
    CommunityTopic topic,
    String value,
    String current,
  ) {
    return ListTile(
      title: Text(value),
      trailing: current == value ? const Icon(Icons.check_rounded) : null,
      onTap: () async {
        await repository.setCommunityCommentRestriction(topic.id, value);

        if (sheetContext.mounted) {
          Navigator.pop(sheetContext);
        }

        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  ListTile _menuTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(leading: Icon(icon), title: Text(title), onTap: onTap);
  }

  Future<void> _editPost(CommunityTopic topic) async {
    final controller = TextEditingController(text: topic.content);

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
              onPressed: () => Navigator.pop(dialogContext),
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
      separatorBuilder: (_, _) => const SizedBox(height: 12),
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
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: .5),
            ),
          ),
          child: const Column(
            children: [
              Icon(Icons.forum_outlined, size: 38),
              SizedBox(height: 12),
              Text(
                'Nothing here yet',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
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
    final rooms = _circles.allRooms;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
      children: [
        Row(
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Circles',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Persistent places for voices, conversation and belonging.',
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: _createCircleFromHome,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.primaryContainer.withValues(alpha: .30),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: scheme.primary.withValues(alpha: .14)),
          ),
          child: Row(
            children: [
              Icon(Icons.explore_outlined, color: scheme.primary),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'Enter when you are curious. Return when it feels familiar. Claim your place only when you choose.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (rooms.isEmpty)
          Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: .35),
              ),
            ),
            child: const Column(
              children: [
                Icon(Icons.circle_outlined, size: 44),
                SizedBox(height: 12),
                Text(
                  'No Circles yet',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 6),
                Text(
                  'Create the first place, or return when someone opens one.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          ...rooms.map(
            (room) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _CircleFeedCard(
                room: room,
                spotlight: repository.isCircleSpotlighted(room.id),
                onOpen: () => _openCircle(room),
                onPromote: () => _promoteCircle(room),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _createCircleFromHome() async {
    final title = TextEditingController();
    final description = TextEditingController();
    var privateCircle = false;

    final result = await showModalBottomSheet<_HomeCircleDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final scheme = Theme.of(context).colorScheme;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              40,
              12,
              MediaQuery.viewInsetsOf(context).bottom + 12,
            ),
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(30),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 5,
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: .16),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Create your Circle',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Create a place people can discover and return to.',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: title,
                        maxLength: 70,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Circle name',
                          prefixIcon: Icon(Icons.circle_outlined),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: description,
                        maxLength: 180,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          alignLabelWithHint: true,
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: privateCircle,
                        onChanged: (value) =>
                            setSheetState(() => privateCircle = value),
                        title: Text(
                          privateCircle ? 'Private Circle' : 'Public Circle',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          privateCircle
                              ? 'Only invited people can enter.'
                              : 'Anyone can discover and enter.',
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton(
                          onPressed: () {
                            final value = title.text.trim();

                            if (value.isEmpty) return;

                            Navigator.of(sheetContext).pop(
                              _HomeCircleDraft(
                                title: value,
                                description: description.text.trim(),
                                isPrivate: privateCircle,
                              ),
                            );
                          },
                          child: const Text(
                            'CREATE CIRCLE',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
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
    );

    title.dispose();
    description.dispose();

    if (result == null || !mounted) return;

    final room = _circles.create(
      title: result.title,
      description: result.description,
      hostId: AppRepository.currentUserId,
      hostName: 'You',
      isPrivate: result.isPrivate,
    );

    if (!mounted) return;

    setState(() {});
    _openCircle(room);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Text(
          'DUDIVO',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: -1),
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
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
                          child: Icon(Icons.person_outline_rounded),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Start a conversation...',
                            style: TextStyle(fontSize: 15),
                          ),
                        ),
                        Icon(Icons.edit_outlined, color: scheme.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: .55),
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
            Expanded(child: _tab == 0 ? _buildFeed() : _buildCircles()),
          ],
        ),
      ),
    );
  }
}

class _HomeCircleDraft {
  final String title;
  final String description;
  final bool isPrivate;

  const _HomeCircleDraft({
    required this.title,
    required this.description,
    required this.isPrivate,
  });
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
      color: selected ? scheme.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
              color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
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
              AuthorIdentity(
                userId: topic.creatorId,
                builder: (context, profile) {
                  final name =
                      profile?.displayName ??
                      repository.getUserName(topic.creatorId);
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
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
                          await repository.toggleCommunityReaction(
                            topicId: topic.id,
                            reaction: emoji,
                          );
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
                      await repository.toggleCommunityReaction(
                        topicId: topic.id,
                        reaction: emoji,
                      );
                    },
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
}

class _VoicePlayer extends StatelessWidget {
  final String path;
  final VoidCallback onPlay;

  const _VoicePlayer({required this.path, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Voice note',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 2),
                Text('Everyone can listen', style: TextStyle(fontSize: 12)),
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
    final live = room.status == VoiceRoomStatus.live;

    final card = Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.circle_outlined, color: scheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          live ? 'LIVE NOW' : 'OFFLINE • still here',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: live
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (spotlight)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(99),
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
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'promote') {
                        onPromote();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem<String>(
                        value: 'promote',
                        child: Text('Promote'),
                      ),
                    ],
                  ),
                ],
              ),
              if (room.description.isNotEmpty) ...[
                const SizedBox(height: 11),
                Text(
                  room.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    height: 1.35,
                  ),
                ),
              ],
              if (spotlight) ...[
                const SizedBox(height: 11),
                Text(
                  '${room.speakerCount} speaking · '
                  '${room.listenerCount} listening',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: onOpen,
                  child: const Text(
                    'ENTER CIRCLE',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (!spotlight) return card;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .18),
            blurRadius: 20,
          ),
        ],
        border: Border.all(color: scheme.primary.withValues(alpha: .40)),
      ),
      child: card,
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
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: const Padding(
          padding: EdgeInsets.all(15),
          child: Row(
            children: [
              CircleAvatar(child: Text('🐥')),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DUDIE',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 2),
                    Text('Your DUDIVO companion'),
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
