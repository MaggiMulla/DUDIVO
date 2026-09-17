import 'dart:io';
import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_topic.dart';
import '../../core/services/premium_access_service.dart';
import '../../core/services/voice_note_service.dart';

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
  final focusNode = FocusNode();

  String? voicePath;
  bool recording = false;
  bool sending = false;

  bool get isPremium {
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
  void dispose() {
    controller.dispose();
    focusNode.dispose();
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
        if (mounted) setState(() => recording = true);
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
        setState(() => recording = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Voice reply unavailable: $e')));
      }
    }
  }

  Future<void> addComment() async {
    final text = controller.text.trim();
    if (text.isEmpty && voicePath == null) return;

    setState(() => sending = true);

    await repository.addCommunityComment(
      topicId: widget.topic.id,
      text: text,
      voicePath: voicePath,
    );

    controller.clear();
    focusNode.unfocus();

    if (mounted) {
      setState(() {
        voicePath = null;
        sending = false;
      });
    }
  }

  void _replyTo(String username) {
    final mention = '@$username ';
    controller.text = mention + controller.text;
    focusNode.requestFocus();
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final comments = repository.getCommentsForTopic(widget.topic.id);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Conversation',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        titleSpacing: 0,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                children: [
                  // Original Post
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: scheme.primaryContainer,
                        backgroundImage:
                            repository.getProfileImage(
                                  widget.topic.creatorId,
                                ) !=
                                null
                            ? FileImage(
                                File(
                                  repository.getProfileImage(
                                    widget.topic.creatorId,
                                  )!,
                                ),
                              )
                            : null,
                        child:
                            repository.getProfileImage(
                                  widget.topic.creatorId,
                                ) ==
                                null
                            ? Icon(Icons.person_rounded, color: scheme.primary)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  repository.getUserName(
                                    widget.topic.creatorId,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  repository.timeAgo(widget.topic.createdAt),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.topic.content.isEmpty
                                  ? widget.topic.title
                                  : widget.topic.content,
                              style: const TextStyle(
                                fontSize: 17,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (widget.topic.voicePath != null) ...[
                              const SizedBox(height: 12),
                              _VoicePlayerBubble(
                                path: widget.topic.voicePath!,
                                onPlay: () =>
                                    voice.play(widget.topic.voicePath!),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Divider(),
                  ),
                  Text(
                    '${comments.length} Comments',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (comments.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      child: Column(
                        children: [
                          Icon(
                            Icons.forum_outlined,
                            size: 48,
                            color: scheme.outline,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No replies yet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Be the first to join the conversation.',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    )
                  else
                    ...comments.map((comment) {
                      final isMine =
                          comment.userId == AppRepository.currentUserId;
                      final authorName = repository.getUserName(comment.userId);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: scheme.surfaceContainerHighest,
                              backgroundImage:
                                  repository.getProfileImage(comment.userId) !=
                                      null
                                  ? FileImage(
                                      File(
                                        repository.getProfileImage(
                                          comment.userId,
                                        )!,
                                      ),
                                    )
                                  : null,
                              child:
                                  repository.getProfileImage(comment.userId) ==
                                      null
                                  ? Icon(
                                      Icons.person,
                                      size: 20,
                                      color: scheme.onSurfaceVariant,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        authorName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        repository.timeAgo(comment.createdAt),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (isMine)
                                        InkWell(
                                          onTap: () async {
                                            await repository
                                                .deleteCommunityComment(
                                                  comment.id,
                                                );
                                            if (mounted) setState(() {});
                                          },
                                          child: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: scheme.error,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  if (comment.text.isNotEmpty)
                                    Text(
                                      comment.text,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.35,
                                      ),
                                    ),
                                  if (comment.voicePath != null) ...[
                                    const SizedBox(height: 8),
                                    _VoicePlayerBubble(
                                      path: comment.voicePath!,
                                      onPlay: () =>
                                          voice.play(comment.voicePath!),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  InkWell(
                                    onTap: () => _replyTo(authorName),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                        horizontal: 2,
                                      ),
                                      child: Text(
                                        'Reply',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: scheme.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: scheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: 0.05),
                    offset: const Offset(0, -4),
                    blurRadius: 16,
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Column(
                children: [
                  if (voicePath != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.graphic_eq_rounded, color: scheme.primary),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Voice reply attached',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => setState(() => voicePath = null),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: recording
                              ? scheme.errorContainer
                              : scheme.surfaceContainerHighest,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: sending ? null : toggleRecording,
                          icon: Icon(
                            recording
                                ? Icons.stop_rounded
                                : Icons.mic_none_rounded,
                            color: recording
                                ? scheme.onErrorContainer
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha: 0.5,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            maxLines: 4,
                            minLines: 1,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'Add a comment...',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          onPressed: sending ? null : addComment,
                          icon: sending
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: scheme.onPrimary,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(
                                  Icons.arrow_upward_rounded,
                                  color: scheme.onPrimary,
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoicePlayerBubble extends StatelessWidget {
  final String path;
  final VoidCallback onPlay;
  const _VoicePlayerBubble({required this.path, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onPlay,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: scheme.onPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Icon(Icons.graphic_eq_rounded, color: scheme.primary, size: 20),
          Icon(Icons.graphic_eq_rounded, color: scheme.primary, size: 20),
          Icon(Icons.graphic_eq_rounded, color: scheme.primary, size: 20),
          const SizedBox(width: 8),
          const Text(
            'Voice',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
