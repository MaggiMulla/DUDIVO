import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_comment.dart';
import '../../core/models/community_topic.dart';
import '../../core/models/user_profile.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/services/voice_note_service.dart';
import '../../core/widgets/dudivo_reaction_picker.dart';
import '../profile/profile_navigation.dart';

class CommunityTopicPage extends StatefulWidget {
  final CommunityTopic topic;

  const CommunityTopicPage({super.key, required this.topic});

  @override
  State<CommunityTopicPage> createState() => _CommunityTopicPageState();
}

class _CommunityTopicPageState extends State<CommunityTopicPage> {
  final repository = AppRepository.instance;
  final controller = TextEditingController();
  final voice = VoiceNoteService.instance;

  String? voicePath;
  String? replyTo;
  bool recording = false;
  bool sending = false;

  bool get isPremium {
    if (repository.currentProfile?.premium == true) {
      return true;
    }

    try {
      return PremiumAccessService.instance.hasPremium(
        AppRepository.currentUserId,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> toggleRecording() async {
    if (!isPremium) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Voice replies are a Premium feature.')),
      );
      return;
    }

    try {
      if (!recording) {
        await voice.startRecording();

        if (mounted) {
          setState(() {
            recording = true;
          });
        }
      } else {
        final path = await voice.stopRecording();

        if (mounted) {
          setState(() {
            recording = false;
            voicePath = path;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          recording = false;
        });

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Voice reply unavailable: $e')));
      }
    }
  }

  Future<void> addComment() async {
    final text = controller.text.trim();

    if (text.isEmpty && voicePath == null) {
      return;
    }

    if (widget.topic.commentsDisabled) {
      return;
    }

    final allowed = await repository.canCurrentUserComment(widget.topic.id);

    if (!allowed) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are not allowed to comment on this post.'),
          ),
        );
      }
      return;
    }

    setState(() {
      sending = true;
    });

    final saved = await repository.addCommunityComment(
      topicId: widget.topic.id,
      text: text,
      voicePath: voicePath,
      parentId: replyTo,
    );

    if (!saved) {
      if (mounted) {
        setState(() {
          sending = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You are not allowed to comment on this post.'),
          ),
        );
      }
      return;
    }

    controller.clear();

    if (mounted) {
      setState(() {
        voicePath = null;
        replyTo = null;
        sending = false;
      });
    }
  }

  Future<void> _commentMenu(CommunityComment comment) async {
    final own = comment.userId == AppRepository.currentUserId;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.emoji_emotions_outlined),
                title: const Text('React'),
                onTap: () => Navigator.pop(sheetContext, 'react'),
              ),
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () => Navigator.pop(sheetContext, 'reply'),
              ),
              ListTile(
                leading: const Icon(Icons.content_copy_rounded),
                title: const Text('Copy text'),
                onTap: () => Navigator.pop(sheetContext, 'copy'),
              ),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: const Text('View profile'),
                onTap: () => Navigator.pop(sheetContext, 'profile'),
              ),
              if (own)
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Edit comment'),
                  onTap: () => Navigator.pop(sheetContext, 'edit'),
                ),
              if (own)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded),
                  title: const Text('Delete comment'),
                  onTap: () => Navigator.pop(sheetContext, 'delete'),
                ),
              if (!own)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Report comment'),
                  onTap: () => Navigator.pop(sheetContext, 'report'),
                ),
              if (!own)
                ListTile(
                  leading: const Icon(Icons.block_rounded),
                  title: const Text('Block user'),
                  onTap: () => Navigator.pop(sheetContext, 'block'),
                ),
            ],
          ),
        );
      },
    );

    if (!mounted || action == null) {
      return;
    }

    switch (action) {
      case 'react':
        final selected = await showModalBottomSheet<String>(
          context: context,
          useSafeArea: true,
          showDragHandle: true,
          backgroundColor: Colors.transparent,
          builder: (sheetContext) => DudivoReactionPicker(
            selectedReaction: repository.getCurrentCommunityReaction(
              widget.topic.id,
              commentId: comment.id,
            ),
            onReact: (emoji) => Navigator.of(sheetContext).pop(emoji),
          ),
        );
        if (selected != null) {
          await repository.setCommunityCommentReaction(
            topicId: widget.topic.id,
            commentId: comment.id,
            reaction: selected,
          );
          if (mounted) setState(() {});
        }
        break;

      case 'profile':
        await ProfileNavigation.open(context, comment.userId);
        break;

      case 'edit':
        final editController = TextEditingController(text: comment.text);
        final edited = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Edit comment'),
            content: TextField(
              controller: editController,
              maxLines: 5,
              autofocus: true,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, editController.text.trim()),
                child: const Text('Save'),
              ),
            ],
          ),
        );
        editController.dispose();
        if (edited != null && edited.isNotEmpty) {
          await repository.updateCommunityComment(comment.id, edited);
          if (mounted) setState(() {});
        }
        break;

      case 'reply':
        setState(() {
          replyTo = comment.id;
          controller.text = '@${repository.getUserName(comment.userId)} ';
          controller.selection = TextSelection.collapsed(
            offset: controller.text.length,
          );
        });
        break;

      case 'copy':
        await Clipboard.setData(ClipboardData(text: comment.text));

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Comment copied.')));
        }
        break;

      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete comment?'),
            content: const Text('This comment will be removed.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (confirmed != true) break;
        await repository.deleteCommunityComment(comment.id);

        if (mounted) {
          setState(() {});
        }
        break;

      case 'report':
        await repository.reportUser(comment.userId, 'harassment');

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Report submitted.')));
        }
        break;

      case 'block':
        repository.blockUser(comment.userId);

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('User blocked.')));
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = repository.getCommentsForTopic(widget.topic.id);

    final roots = comments
        .where((comment) => comment.parentId == null)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Conversation')),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                _PostHeader(topic: widget.topic, repository: repository),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Comments',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    Text(
                      '${comments.length}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (widget.topic.commentsDisabled)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Comments are restricted by the post creator.'),
                  ),
                if (roots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: Text('Be the first to respond.')),
                  ),
                ...roots.map((comment) {
                  final replies = comments
                      .where((item) => item.parentId == comment.id)
                      .toList();

                  return _CommentTile(
                    comment: comment,
                    repository: repository,
                    replies: replies,
                    onMenu: () => _commentMenu(comment),
                    onReplyMenu: _commentMenu,
                    onReact: (emoji) async {
                      await repository.setCommunityCommentReaction(
                        topicId: widget.topic.id,
                        commentId: comment.id,
                        reaction: emoji,
                      );
                      if (mounted) setState(() {});
                    },
                    onOpenProfile: () =>
                        ProfileNavigation.open(context, comment.userId),
                    onCopyCode: () => _copyCode(comment.userId),
                    onPlayVoice: voice.play,
                  );
                }),
              ],
            ),
          ),
          if (!widget.topic.commentsDisabled)
            _Composer(
              controller: controller,
              sending: sending,
              recording: recording,
              voiceReady: voicePath != null,
              replyingTo: replyTo == null
                  ? null
                  : 'Replying to ${repository.getUserName(_replyUserId(comments))}',
              onCancelReply: () {
                setState(() {
                  replyTo = null;
                  controller.clear();
                });
              },
              onRecord: toggleRecording,
              onSend: addComment,
              isPremium: isPremium,
            )
          else
            const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Comments are currently restricted.'),
              ),
            ),
        ],
      ),
    );
  }

  String _replyUserId(List<CommunityComment> comments) {
    if (replyTo == null) {
      return '';
    }

    for (final comment in comments) {
      if (comment.id == replyTo) {
        return comment.userId;
      }
    }

    return '';
  }

  Future<void> _copyCode(String userId) async {
    final profile =
        repository.getUserProfile(userId) ??
        await ProfileService.instance.getProfile(userId);

    final code =
        profile?.profileCode ??
        repository.personForUserId(userId)?.profileCode ??
        '';

    if (code.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: code));

    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('DUDIVO Code copied.')));
    }
  }
}

class _PostHeader extends StatelessWidget {
  final CommunityTopic topic;
  final AppRepository repository;

  const _PostHeader({required this.topic, required this.repository});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(
                  userId: topic.creatorId,
                  radius: 24,
                  onTap: () => ProfileNavigation.open(context, topic.creatorId),
                ),
                const SizedBox(width: 10),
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
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (topic.content.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                topic.content,
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (topic.voicePath != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () =>
                    VoiceNoteService.instance.play(topic.voicePath!),
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Listen to voice note'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final CommunityComment comment;
  final AppRepository repository;
  final List<CommunityComment> replies;
  final VoidCallback onMenu;
  final Future<void> Function(CommunityComment) onReplyMenu;
  final Future<void> Function(String) onReact;
  final VoidCallback onOpenProfile;
  final VoidCallback onCopyCode;
  final Future<void> Function(String) onPlayVoice;

  const _CommentTile({
    required this.comment,
    required this.repository,
    required this.replies,
    required this.onMenu,
    required this.onReplyMenu,
    required this.onReact,
    required this.onOpenProfile,
    required this.onCopyCode,
    required this.onPlayVoice,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onLongPress: onMenu,
          child: Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 9, 6, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: onOpenProfile,
                        onLongPress: onCopyCode,
                        child: _Avatar(
                          userId: comment.userId,
                          radius: 19,
                          onTap: onOpenProfile,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: GestureDetector(
                          onTap: onOpenProfile,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                repository.getUserName(comment.userId),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                repository.timeAgo(comment.createdAt),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: onMenu,
                        icon: const Icon(Icons.more_horiz_rounded, size: 20),
                      ),
                    ],
                  ),
                  if (comment.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 47, top: 4),
                      child: Text(comment.text),
                    ),
                  if (comment.voicePath != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 47, top: 6),
                      child: OutlinedButton.icon(
                        onPressed: () => onPlayVoice(comment.voicePath!),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Listen'),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(left: 42, top: 5),
                    child: Row(
                      children: [
                        DudivoReactionTrigger(
                          selectedReaction: repository
                              .getCurrentCommunityReaction(
                                comment.topicId,
                                commentId: comment.id,
                              ),
                          hasReacted:
                              repository.getCurrentCommunityReaction(
                                comment.topicId,
                                commentId: comment.id,
                              ) !=
                              null,
                          onReact: onReact,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${repository.getReactionTotal(comment.topicId, commentId: comment.id)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ...replies.map(
          (reply) => Padding(
            padding: const EdgeInsets.only(left: 34),
            child: GestureDetector(
              onLongPress: () => onReplyMenu(reply),
              child: Card(
                child: ListTile(
                  leading: _Avatar(
                    userId: reply.userId,
                    radius: 16,
                    onTap: () => ProfileNavigation.open(context, reply.userId),
                  ),
                  title: Text(
                    repository.getUserName(reply.userId),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(reply.text),
                  trailing: IconButton(
                    onPressed: () => onReplyMenu(reply),
                    icon: const Icon(Icons.more_horiz_rounded, size: 18),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  final String userId;
  final double radius;
  final VoidCallback? onTap;

  const _Avatar({required this.userId, required this.radius, this.onTap});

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
          child: CircleAvatar(
            radius: radius,
            backgroundImage: image,
            child: image == null
                ? Text(
                    name.isEmpty ? '?' : name[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  )
                : null,
          ),
        );
      },
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final bool recording;
  final bool voiceReady;
  final bool isPremium;
  final String? replyingTo;
  final VoidCallback onCancelReply;
  final VoidCallback onRecord;
  final VoidCallback onSend;

  const _Composer({
    required this.controller,
    required this.sending,
    required this.recording,
    required this.voiceReady,
    required this.replyingTo,
    required this.onCancelReply,
    required this.onRecord,
    required this.onSend,
    required this.isPremium,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Material(
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Column(
            children: [
              if (replyingTo != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        replyingTo!,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onCancelReply,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      maxLines: 4,
                      minLines: 1,
                      decoration: const InputDecoration(
                        hintText: 'Write a comment',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  IconButton.filledTonal(
                    onPressed: sending ? null : onRecord,
                    icon: Icon(
                      recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    onPressed: sending ? null : onSend,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
              if (voiceReady)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: Text('Voice reply ready. Everyone can listen.'),
                  ),
                ),
              if (!isPremium)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: Text(
                      'Voice replies are Premium-only to create; everyone can listen.',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
