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

    setState(() {
      sending = true;
    });

    await repository.addCommunityComment(
      topicId: widget.topic.id,
      text: text,
      voicePath: voicePath,
    );

    controller.clear();

    if (mounted) {
      setState(() {
        voicePath = null;
        sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = repository.getCommentsForTopic(widget.topic.id);

    return Scaffold(
      appBar: AppBar(title: const Text('Conversation')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.topic.content.isEmpty
                  ? widget.topic.title
                  : widget.topic.content,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              '${repository.getUserName(widget.topic.creatorId)} · '
              '${repository.timeAgo(widget.topic.createdAt)}',
            ),
            const SizedBox(height: 18),
            Text(
              'Comments (${comments.length})',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: comments.isEmpty
                  ? const Center(child: Text('Be the first to respond.'))
                  : ListView.separated(
                      itemCount: comments.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final comment = comments[index];

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        repository.getUserName(comment.userId),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (comment.userId ==
                                        AppRepository.currentUserId)
                                      PopupMenuButton<String>(
                                        onSelected: (value) async {
                                          if (value != 'delete') {
                                            return;
                                          }

                                          await repository
                                              .deleteCommunityComment(
                                                comment.id,
                                              );

                                          if (mounted) {
                                            setState(() {});
                                          }
                                        },
                                        itemBuilder: (_) => const [
                                          PopupMenuItem<String>(
                                            value: 'delete',
                                            child: Text('Delete comment'),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                                if (comment.text.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(comment.text),
                                ],
                                if (comment.voicePath != null) ...[
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        voice.play(comment.voicePath!),
                                    icon: const Icon(Icons.play_arrow_rounded),
                                    label: const Text('Listen to voice reply'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Write a comment',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: sending ? null : toggleRecording,
                  icon: Icon(
                    recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                  ),
                  label: Text(recording ? 'Stop' : 'Voice'),
                ),
                const SizedBox(width: 8),
                if (voicePath != null)
                  const Expanded(child: Text('Voice reply ready.', maxLines: 2))
                else
                  const Spacer(),
                FilledButton(
                  onPressed: sending ? null : addComment,
                  child: const Text('Send'),
                ),
              ],
            ),
            if (!isPremium)
              const Padding(
                padding: EdgeInsets.only(top: 7),
                child: Text(
                  'Free users can read, write and listen. Premium is required only to post a voice reply.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
