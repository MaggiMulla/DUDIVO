import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/services/voice_room_service.dart';
import '../../core/models/community_topic.dart';
import '../../core/models/user_profile.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/pulse_service.dart';
import '../../core/services/voice_note_service.dart';
import '../chat/chat_page.dart';
import '../profile/profile_navigation.dart';
import '../../core/services/profile_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/services/public_link_service.dart';
import '../../core/widgets/dudivo_reaction_picker.dart';
import '../community/community_topic_page.dart';
import '../dudie/dudie_page.dart';
import '../rooms/voice_room_page.dart';
import '../premium/visitors_page.dart';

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

    _pulseSubscription = _pulse.stream.listen((_) {
      if (!mounted) return;
      setState(() {});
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

  void _openVoiceRoom(VoiceRoom room) {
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
                14,
                10,
                14,
                MediaQuery.of(context).viewInsets.bottom + 14,
              ),
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.forum_rounded,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Start a conversation',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text('Share something people can respond to.'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: .42),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                        ),
                        child: TextField(
                          controller: textController,
                          autofocus: true,
                          minLines: 5,
                          maxLines: 9,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'What is on your mind?',
                            border: InputBorder.none,
                            counterText: '',
                            contentPadding: EdgeInsets.all(18),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: saving ? null : toggleRecording,
                              icon: Icon(
                                recording
                                    ? Icons.stop_rounded
                                    : Icons.mic_none_rounded,
                              ),
                              label: Text(
                                recording
                                    ? 'Stop voice note'
                                    : 'Add voice note',
                              ),
                            ),
                          ),
                          if (voicePath != null) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.check_circle_rounded, size: 20),
                          ],
                        ],
                      ),
                      if (voicePath != null)
                        const Padding(
                          padding: EdgeInsets.only(top: 7),
                          child: Text('Voice note ready. Everyone can listen.'),
                        ),
                      if (!_isPremium)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'Voice-note posting requires Premium. Text posts are free.',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: saving ? null : post,
                          icon: saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                          label: Text(
                            saving ? 'Posting...' : 'Post conversation',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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

  Future<void> _promoteVoiceRoom(VoiceRoom room) async {
    const cost = 50;

    final success = await repository.promoteVoiceRoom(
      roomId: room.id,
      cost: cost,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'DUDIVO Spotlight is now active for this V.R.'
              : 'You need $cost DUDIVO Coins to promote this V.R.',
        ),
      ),
    );

    setState(() {});
  }

  Future<void> _postMenu(CommunityTopic topic) async {
    final own = topic.creatorId == AppRepository.currentUserId;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final items = own
            ? const [
                ['edit', 'Edit Post'],
                ['delete', 'Delete post'],
                ['promote', 'Promote'],
                ['copy_post', 'Copy post link'],
                ['copy_profile', 'Copy user profile link'],
                ['copy_text', 'Copy text'],
                ['mute', 'Mute post'],
                ['restrict', 'Set comment restriction'],
              ]
            : const [
                ['copy_post', 'Copy post link'],
                ['copy_profile', 'Copy user profile link'],
                ['report', 'Report post'],
                ['block', 'Block user'],
                ['promote', 'Promote'],
                ['not_interested', 'Not interested'],
                ['mute_user', 'Mute user'],
                ['copy_text', 'Copy text'],
                ['mute', 'Mute post'],
              ];

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * .75,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.only(
                left: 4,
                right: 4,
                top: 4,
                bottom: 16,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, index) {
                final item = items[index];

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  leading: Icon(_postMenuIcon(item[0])),
                  title: Text(item[1]),
                  onTap: () => Navigator.pop(sheetContext, item[0]),
                );
              },
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    switch (action) {
      case 'edit':
        await _editPost(topic);
        break;

      case 'delete':
        await _deletePost(topic);
        break;

      case 'promote':
        await _promotePost(topic);
        break;

      case 'copy_post':
        try {
          final code = await PublicLinkService.instance.publishPost(topic);
          await _copyText(
            'https://dudivo.web.app/post/$code',
            'DUDIVO post link copied.',
          );
        } catch (error) {
          debugPrint('DUDIVO post link publishing failed -> $error');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not create the post link. Please try again.',
                ),
              ),
            );
          }
        }
        break;

      case 'copy_profile':
        try {
          String? profileCode;

          if (topic.creatorId == AppRepository.currentUserId) {
            if (!repository.profileSettings.discoverable) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Enable profile discoverability before sharing your profile link.',
                    ),
                  ),
                );
              }
              break;
            }

            profileCode = await PublicLinkService.instance
                .publishCurrentProfile(discoverable: true);
          } else {
            profileCode = await PublicLinkService.instance.getPublicProfileCode(
              topic.creatorId,
            );
          }

          if (!mounted) return;

          if (profileCode == null || profileCode.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('This profile is not available to share.'),
              ),
            );
          } else {
            await _copyText(
              'https://dudivo.web.app/profile/$profileCode',
              'DUDIVO profile link copied.',
            );
          }
        } catch (error) {
          debugPrint('DUDIVO profile link publishing failed -> $error');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not create the profile link. Please try again.',
                ),
              ),
            );
          }
        }
        break;

      case 'copy_text':
        await _copyText(topic.content, 'Post text copied.');
        break;

      case 'mute':
        await repository.muteCommunityTopic(topic.id);

        if (mounted) {
          setState(() {});
        }
        break;

      case 'not_interested':
        await repository.hideCommunityTopic(topic.id);

        if (mounted) {
          setState(() {});
        }
        break;

      case 'mute_user':
        final currentTopics = List<CommunityTopic>.from(
          repository.communityTopics,
        );

        for (final item in currentTopics) {
          if (item.creatorId == topic.creatorId) {
            await repository.muteCommunityTopic(item.id);
          }
        }

        if (mounted) {
          setState(() {});
        }
        break;

      case 'block':
        repository.blockUser(topic.creatorId);
        await repository.hideCommunityTopic(topic.id);

        if (mounted) {
          setState(() {});
        }
        break;

      case 'report':
        await _reportPost(topic);
        break;

      case 'restrict':
        await _setCommentRestriction(topic);
        break;
    }
  }

  IconData _postMenuIcon(String key) {
    switch (key) {
      case 'edit':
        return Icons.edit_rounded;
      case 'delete':
        return Icons.delete_outline_rounded;
      case 'promote':
        return Icons.auto_awesome_rounded;
      case 'copy_post':
        return Icons.link_rounded;
      case 'copy_profile':
        return Icons.person_outline_rounded;
      case 'copy_text':
        return Icons.content_copy_rounded;
      case 'report':
        return Icons.flag_outlined;
      case 'block':
        return Icons.block_rounded;
      case 'not_interested':
        return Icons.remove_circle_outline_rounded;
      case 'mute_user':
        return Icons.volume_off_outlined;
      case 'mute':
        return Icons.notifications_off_outlined;
      case 'restrict':
        return Icons.comments_disabled_outlined;
      default:
        return Icons.more_horiz_rounded;
    }
  }

  Future<void> _copyText(String value, String message) async {
    if (value.trim().isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: value));

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _reportPost(CommunityTopic topic) async {
    final reasons = SafetyService.reportReasons;

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Report post'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: reasons.length,
              itemBuilder: (_, index) {
                return ListTile(
                  title: Text(reasons[index]),
                  onTap: () => Navigator.pop(dialogContext, reasons[index]),
                );
              },
            ),
          ),
        );
      },
    );

    if (!mounted || reason == null) {
      return;
    }

    await repository.reportUser(topic.creatorId, reason);

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Report submitted.')));
    }
  }

  Future<void> _setCommentRestriction(CommunityTopic topic) async {
    final result =
        await showModalBottomSheet<
          ({CommentRestriction restriction, List<String> ids})
        >(
          context: context,
          showDragHandle: true,
          builder: (sheetContext) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Who can comment?',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.public_rounded),
                    title: const Text('Everyone'),
                    subtitle: const Text('Anyone can comment on this post.'),
                    onTap: () {
                      Navigator.pop(sheetContext, (
                        restriction: CommentRestriction.everyone,
                        ids: <String>[],
                      ));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.star_rounded),
                    title: const Text('Favourites'),
                    subtitle: const Text('Only your Favourites can comment.'),
                    onTap: () {
                      Navigator.pop(sheetContext, (
                        restriction: CommentRestriction.favourites,
                        ids: <String>[],
                      ));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.auto_awesome_rounded),
                    title: const Text('Fav Of'),
                    subtitle: const Text(
                      'Only people who marked you as Favourite can comment.',
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext, (
                        restriction: CommentRestriction.favOf,
                        ids: <String>[],
                      ));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_search_rounded),
                    title: const Text('Specific people'),
                    subtitle: const Text(
                      'Choose people from your existing connections.',
                    ),
                    onTap: () async {
                      final ids = repository.echoes
                          .expand(
                            (echo) => <String>[echo.fromUserId, echo.toUserId],
                          )
                          .where(
                            (id) =>
                                id.trim().isNotEmpty &&
                                id != AppRepository.currentUserId,
                          )
                          .toSet()
                          .toList();

                      if (ids.isEmpty) {
                        if (sheetContext.mounted) {
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No available connections to choose from yet.',
                              ),
                            ),
                          );
                        }
                        return;
                      }

                      final selected = <String>{};

                      final chosen = await showModalBottomSheet<List<String>>(
                        context: sheetContext,
                        isScrollControlled: true,
                        showDragHandle: true,
                        builder: (peopleContext) {
                          return StatefulBuilder(
                            builder: (context, setLocalState) {
                              return SafeArea(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          20,
                                          8,
                                          20,
                                          12,
                                        ),
                                        child: Align(
                                          alignment: Alignment.centerLeft,
                                          child: Text(
                                            'Choose people',
                                            style: TextStyle(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ),
                                      ...ids.map(
                                        (id) => CheckboxListTile(
                                          value: selected.contains(id),
                                          title: Text(
                                            repository.getUserName(id),
                                          ),
                                          onChanged: (value) {
                                            setLocalState(() {
                                              if (value == true) {
                                                selected.add(id);
                                              } else {
                                                selected.remove(id);
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          20,
                                          8,
                                          20,
                                          8,
                                        ),
                                        child: SizedBox(
                                          width: double.infinity,
                                          child: FilledButton(
                                            onPressed: selected.isEmpty
                                                ? null
                                                : () => Navigator.pop(
                                                    peopleContext,
                                                    selected.toList(),
                                                  ),
                                            child: const Text('Done'),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      );

                      if (chosen == null || chosen.isEmpty) {
                        return;
                      }

                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext, (
                          restriction: CommentRestriction.specificPeople,
                          ids: chosen,
                        ));
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );

    if (result == null) {
      return;
    }

    await repository.setCommunityCommentRestriction(
      topic.id,
      result.restriction,
      allowedCommenterIds: result.ids,
    );

    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (result.restriction) {
            CommentRestriction.everyone => 'Comments are open to everyone.',
            CommentRestriction.favourites =>
              'Only your Favourites can comment.',
            CommentRestriction.favOf => 'Only your Fav Of can comment.',
            CommentRestriction.specificPeople =>
              'Comments are limited to the selected people.',
          }),
        ),
      );
    }
  }

  Future<void> _editPost(CommunityTopic topic) async {
    final controller = TextEditingController(text: topic.content);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final scheme = Theme.of(context).colorScheme;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                10,
                14,
                MediaQuery.of(context).viewInsets.bottom + 14,
              ),
              child: Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(28),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.edit_rounded,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Edit post',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Keep the conversation, refine the message.',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest.withValues(
                            alpha: .42,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: TextField(
                          controller: controller,
                          autofocus: true,
                          minLines: 6,
                          maxLines: 10,
                          maxLength: 500,
                          textCapitalization: TextCapitalization.sentences,
                          onChanged: (_) => setSheetState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Update your conversation...',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.all(18),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${controller.text.length}/500',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: controller.text.trim().isEmpty
                                  ? null
                                  : () async {
                                      final updatedContent = controller.text
                                          .trim();
                                      await repository.updateCommunityTopic(
                                        topicId: topic.id,
                                        title: topic.title,
                                        content: updatedContent,
                                      );

                                      try {
                                        await PublicLinkService.instance
                                            .updatePublishedPost(
                                              postId: topic.id,
                                              title: topic.title,
                                              content: updatedContent,
                                            );
                                      } catch (error) {
                                        debugPrint(
                                          'DUDIVO shared post update failed -> $error',
                                        );
                                        if (sheetContext.mounted) {
                                          ScaffoldMessenger.of(
                                            sheetContext,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Post saved here, but its shared link could not be updated.',
                                              ),
                                            ),
                                          );
                                        }
                                      }

                                      if (sheetContext.mounted) {
                                        Navigator.pop(sheetContext);
                                      }
                                      if (mounted) {
                                        setState(() {});
                                      }
                                    },
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Save changes'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    controller.dispose();
  }

  Future<void> _deletePost(CommunityTopic topic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded),
        title: const Text('Delete post?'),
        content: const Text(
          'This will permanently remove the post and its comments from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    var cloudDeleteFailed = false;
    try {
      await PublicLinkService.instance.deletePublishedPost(topic.id);
    } catch (error) {
      cloudDeleteFailed = true;
      debugPrint('DUDIVO shared post deletion failed -> $error');
    }

    await repository.deleteCommunityTopic(topic.id);

    if (mounted) {
      setState(() {});
      if (cloudDeleteFailed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Post deleted here, but its shared link may remain available.',
            ),
          ),
        );
      }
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

  Widget _buildVoiceRooms() {
    final rooms = _circles.liveRooms;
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
                    'V.R',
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
              onPressed: _createVoiceRoomFromHome,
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
                  'No V.Rs yet',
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
              child: _VoiceRoomFeedCard(
                room: room,
                spotlight: repository.isVoiceRoomSpotlighted(room.id),
                onOpen: () => _openVoiceRoom(room),
                onPromote: () => _promoteVoiceRoom(room),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _createVoiceRoomFromHome() async {
    final title = TextEditingController();
    final description = TextEditingController();
    var privateVoiceRoom = false;

    final result = await showModalBottomSheet<_HomeVoiceRoomDraft>(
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
                        'Create your V.R',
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
                          labelText: 'V.R name',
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
                        value: privateVoiceRoom,
                        onChanged: (value) =>
                            setSheetState(() => privateVoiceRoom = value),
                        title: Text(
                          privateVoiceRoom ? 'Private V.R' : 'Public V.R',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        subtitle: Text(
                          privateVoiceRoom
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
                              _HomeVoiceRoomDraft(
                                title: value,
                                description: description.text.trim(),
                                isPrivate: privateVoiceRoom,
                              ),
                            );
                          },
                          child: const Text(
                            'CREATE V.R',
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
      hostName: repository.getUserName(AppRepository.currentUserId),
      isPrivate: result.isPrivate,
    );

    if (!mounted) return;

    setState(() {});
    _openVoiceRoom(room);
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
          IconButton(
            tooltip: 'Visitors',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      VisitorsPage(userId: AppRepository.currentUserId),
                ),
              );
            },
            icon: const Icon(Icons.visibility_outlined),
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
                        _FeedAvatar(
                          userId: AppRepository.currentUserId,
                          radius: 20,
                          onTap: () => ProfileNavigation.open(
                            context,
                            AppRepository.currentUserId,
                          ),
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
                        label: 'V.R',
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
            Expanded(child: _tab == 0 ? _buildFeed() : _buildVoiceRooms()),
          ],
        ),
      ),
    );
  }
}

class _HomeVoiceRoomDraft {
  final String title;
  final String description;
  final bool isPrivate;

  const _HomeVoiceRoomDraft({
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

class _ReactionSummary extends StatelessWidget {
  final String topicId;
  final AppRepository repository;
  final VoidCallback onChanged;

  const _ReactionSummary({
    required this.topicId,
    required this.repository,
    required this.onChanged,
  });

  Future<void> _showReactionUsers(BuildContext context, String reaction) async {
    final users = repository.getCommunityReactionsForType(topicId, reaction);

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Row(
                    children: [
                      Text(reaction, style: const TextStyle(fontSize: 28)),
                      const SizedBox(width: 10),
                      Text(
                        '${users.length}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: users.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(28),
                          child: Text('No reactions yet.'),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: users.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final item = users[index];

                            return ListTile(
                              leading: _FeedAvatar(
                                userId: item.userId,
                                radius: 21,
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  ProfileNavigation.open(context, item.userId);
                                },
                                onLongPress: () {},
                              ),
                              title: Text(
                                repository.getUserName(item.userId),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              trailing: Text(
                                reaction,
                                style: const TextStyle(fontSize: 22),
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                ProfileNavigation.open(context, item.userId);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAll(BuildContext context) async {
    final types = repository.getCommunityReactionTypes(topicId);

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Reactions',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: types.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(28),
                          child: Text('No reactions yet.'),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: types.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final reaction = types[index];
                            final count = repository.getReactionCount(
                              topicId,
                              reaction,
                            );

                            return ListTile(
                              leading: Text(
                                reaction,
                                style: const TextStyle(fontSize: 27),
                              ),
                              title: Text(
                                '$count ${count == 1 ? 'reaction' : 'reactions'}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _showReactionUsers(context, reaction);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final types = repository.getCommunityReactionTypes(topicId);
    final current = repository.getCurrentCommunityReaction(topicId);
    final visible = types.take(4).toList();
    final hiddenCount = types.length > 4 ? types.length - 4 : 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DudivoReactionTrigger(
          selectedReaction: current,
          hasReacted: current != null,
          onReact: (reaction) async {
            await repository.setCommunityReaction(
              topicId: topicId,
              reaction: reaction,
            );
            onChanged();
          },
        ),
        if (visible.isNotEmpty) const SizedBox(width: 5),
        if (visible.isNotEmpty)
          GestureDetector(
            onTap: () => _showAll(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final reaction in visible)
                  GestureDetector(
                    onLongPress: () => _showReactionUsers(context, reaction),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 1,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(reaction, style: const TextStyle(fontSize: 19)),
                          Text(
                            '${repository.getReactionCount(topicId, reaction)}',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (hiddenCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 5),
                    child: Text(
                      '+$hiddenCount',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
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

    final comments = repository.getCommentsForTopic(topic.id).length;

    final card = Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FeedAvatar(
                    userId: topic.creatorId,
                    radius: 22,
                    onTap: () =>
                        ProfileNavigation.open(context, topic.creatorId),
                    onLongPress: () =>
                        _copyProfileCode(context, topic.creatorId, repository),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: GestureDetector(
                      onTap: () =>
                          ProfileNavigation.open(context, topic.creatorId),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            repository.getUserName(topic.creatorId),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 2),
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
                  ),
                  if (spotlight) const _SpotlightBadge(),
                  IconButton(
                    onPressed: onMenu,
                    tooltip: 'Post options',
                    icon: const Icon(Icons.more_horiz_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (topic.content.isNotEmpty)
                Text(
                  topic.content,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.4,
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
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: _ReactionSummary(
                      topicId: topic.id,
                      repository: repository,
                      onChanged: onLike,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 19,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$comments',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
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
        border: Border.all(color: scheme.primary.withValues(alpha: .45)),
      ),
      child: card,
    );
  }

  static Future<void> _copyProfileCode(
    BuildContext context,
    String userId,
    AppRepository repository,
  ) async {
    final person = repository.personForUserId(userId);

    final profile = repository.getUserProfile(userId);

    final code = profile?.profileCode.isNotEmpty == true
        ? profile!.profileCode
        : person?.profileCode ?? '';

    if (code.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: code));

    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('DUDIVO Code copied.')));
    }
  }
}

class _SpotlightBadge extends StatelessWidget {
  const _SpotlightBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 14, color: scheme.primary),
          const SizedBox(width: 4),
          Text(
            'DUDIVO Spotlight',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedAvatar extends StatelessWidget {
  final String userId;
  final double radius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _FeedAvatar({
    required this.userId,
    required this.radius,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserProfile?>(
      future: ProfileService.instance.getProfile(userId),
      builder: (context, snapshot) {
        final profile =
            snapshot.data ?? AppRepository.instance.getUserProfile(userId);

        final path = profile?.profileImagePath ?? profile?.avatarUrl;

        ImageProvider? image;

        if (path != null && path.trim().isNotEmpty) {
          final value = path.trim();

          if (value.startsWith('http://') || value.startsWith('https://')) {
            image = NetworkImage(value);
          } else {
            final file = File(value);

            if (file.existsSync()) {
              image = FileImage(file);
            }
          }
        }

        final name =
            (profile?.name ?? AppRepository.instance.getUserName(userId))
                .trim();

        return GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: CircleAvatar(
            radius: radius,
            backgroundImage: image,
            child: image == null
                ? Text(
                    name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: radius * .72,
                    ),
                  )
                : null,
          ),
        );
      },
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

class _VoiceRoomFeedCard extends StatelessWidget {
  final VoiceRoom room;
  final bool spotlight;
  final VoidCallback onOpen;
  final VoidCallback onPromote;

  const _VoiceRoomFeedCard({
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
                    'ENTER V.R',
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
