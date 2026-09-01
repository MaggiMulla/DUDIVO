import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/circle_membership.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/voice_room_service.dart';

import '../../core/models/circle_governance.dart';
import '../../core/services/circle_governance_service.dart';
import 'widgets/circle_user_action_sheet.dart';

class VoiceRoomPage extends StatefulWidget {
  final String roomId;
  final String title;
  final String? subtitle;

  const VoiceRoomPage({
    super.key,
    required this.roomId,
    required this.title,
    this.subtitle,
  });

  @override
  State<VoiceRoomPage> createState() => _VoiceRoomPageState();
}

class _VoiceRoomPageState extends State<VoiceRoomPage> {
  final service = VoiceRoomService.instance;
  final governance = CircleGovernanceService.instance;
  final messageController = TextEditingController();
  final scrollController = ScrollController();

  String get currentUserId => AppRepository.currentUserId;
  static const currentUserName = 'You';

  CircleAuthority authorityOf(String userId) =>
      governance.authority(roomId: widget.roomId, userId: userId);

  bool get canManageCircle => governance.canManagePermanentModeration(
    roomId: widget.roomId,
    userId: currentUserId,
  );

  bool get viewerIsOwner =>
      governance.isOwner(roomId: widget.roomId, userId: currentUserId);

  bool chatOpen = true;

  VoiceRoomParticipant? get me =>
      service.participant(widget.roomId, currentUserId);

  bool get isOwnerOrCoOwner {
    final role = me?.role;

    return role == VoiceRoomRole.owner || role == VoiceRoomRole.admin;
  }

  CircleGravityPrompt get circleGravity => service.circleGravityPrompt(
    roomId: widget.roomId,
    userId: currentUserId,
    circleName: widget.title,
  );

  void claimYourPlace() {
    final claimed = service.claimYourPlace(
      roomId: widget.roomId,
      userId: currentUserId,
      userName: currentUserName,
    );

    if (!claimed || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('✨ Your place in ${widget.title} is now yours.')),
    );

    refresh();
  }

  @override
  void initState() {
    super.initState();

    if (!governance.canEnter(roomId: widget.roomId, userId: currentUserId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You cannot enter this Circle because you are banned.',
            ),
          ),
        );

        Navigator.of(context).maybePop();
      });
      return;
    }

    service.joinAsListener(
      roomId: widget.roomId,
      userId: currentUserId,
      userName: currentUserName,
    );
  }

  @override
  void dispose() {
    service.leave(roomId: widget.roomId, userId: currentUserId);
    governance.clearSessionRoles(widget.roomId);

    messageController.dispose();
    scrollController.dispose();

    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void sendRoomReaction(String emoji) {
    refresh();
  }

  void sendMessage() {
    final text = messageController.text.trim();
    if (text.isEmpty) return;

    service.addMessage(
      roomId: widget.roomId,
      userId: currentUserId,
      userName: currentUserName,
      text: text,
    );

    messageController.clear();
    refresh();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void reactToMessage(String messageId, String emoji) {
    service.addReaction(
      roomId: widget.roomId,
      messageId: messageId,
      userId: currentUserId,
      emoji: emoji,
    );

    refresh();
  }

  void raiseHand() {
    service.requestToSpeak(
      roomId: widget.roomId,
      userId: currentUserId,
      userName: currentUserName,
    );

    refresh();
  }

  void toggleMute() {
    service.toggleMute(roomId: widget.roomId, userId: currentUserId);

    refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gravity = circleGravity;
    final people = service.participants(widget.roomId);

    final speakers = people
        .where(
          (person) =>
              person.role == VoiceRoomRole.owner ||
              person.role == VoiceRoomRole.admin ||
              person.role == VoiceRoomRole.speaker,
        )
        .toList();

    final listeners = people
        .where((person) => person.role == VoiceRoomRole.listener)
        .toList();

    final messages = service.messages(widget.roomId);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            if (widget.subtitle != null)
              Text(widget.subtitle!, style: theme.textTheme.bodySmall),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'People in Circle',
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => _PeopleSheet(
                  speakers: speakers,
                  listeners: listeners,
                  canManage: isOwnerOrCoOwner,
                  onApprove: (userId) {
                    service.approveSpeaker(
                      roomId: widget.roomId,
                      userId: userId,
                    );
                    Navigator.pop(context);
                    refresh();
                  },
                  onRemove: (userId) {
                    service.removeSpeaker(
                      roomId: widget.roomId,
                      userId: userId,
                    );
                    Navigator.pop(context);
                    refresh();
                  },
                ),
              );
            },
            icon: Badge(
              isLabelVisible: people.isNotEmpty,
              label: Text(people.length.toString()),
              child: const Icon(Icons.people_alt_rounded),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 210),
            children: [
              if (gravity.eligible) ...[
                _CircleGravityCard(prompt: gravity, onClaim: claimYourPlace),
                const SizedBox(height: 16),
              ],
              _RoomHeader(
                title: widget.title,
                speakerCount: speakers.length,
                listenerCount: listeners.length,
              ),
              const SizedBox(height: 24),
              const _SectionLabel(icon: Icons.mic_rounded, title: 'On stage'),
              const SizedBox(height: 12),
              if (speakers.isEmpty)
                const _EmptyStage()
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 14,
                  children: speakers
                      .map(
                        (person) => GestureDetector(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              showDragHandle: true,
                              builder: (_) => CircleUserActionSheet(
                                roomId: widget.roomId,
                                roomName: widget.title,
                                actorId: currentUserId,
                                actorName: currentUserName,
                                targetUserId: person.userId,
                                targetUserName: person.name,
                                targetOnPanel: true,
                                onMoveToListeners: () {
                                  if (governance.canSessionModerate(
                                    roomId: widget.roomId,
                                    userId: currentUserId,
                                  )) {
                                    service.moveToListener(
                                      roomId: widget.roomId,
                                      userId: person.userId,
                                    );
                                    refresh();
                                  }
                                },
                              ),
                            );
                          },
                          child: _SpeakerAvatar(participant: person),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 24),
              const _SectionLabel(
                icon: Icons.headphones_rounded,
                title: 'Listening',
              ),
              const SizedBox(height: 12),
              if (listeners.isEmpty)
                const Text('No listeners yet.')
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: listeners
                      .map(
                        (person) => Chip(
                          avatar: const Icon(Icons.person_rounded, size: 18),
                          label: Text(person.name),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 26),

              Row(
                children: [
                  const Expanded(
                    child: _SectionLabel(
                      icon: Icons.forum_rounded,
                      title: 'Circle chat',
                    ),
                  ),
                  Text(
                    '${messages.length} messages',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (chatOpen)
                ...messages.map(
                  (message) => _ChatMessage(
                    message: message,
                    mine: message.userId == currentUserId,
                    onReaction: (emoji) => reactToMessage(message.id, emoji),
                  ),
                ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (chatOpen)
                  _MessageComposer(
                    controller: messageController,
                    onSend: sendMessage,
                  ),
                _BottomControls(
                  participant: me,
                  chatOpen: chatOpen,
                  onMute: toggleMute,
                  onRaise: raiseHand,
                  onChat: () {
                    setState(() {
                      chatOpen = !chatOpen;
                    });
                  },
                  onReaction: (emoji) {
                    sendRoomReaction(emoji);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PeopleSheet extends StatelessWidget {
  final List<dynamic> speakers;
  final List<dynamic> listeners;
  final bool canManage;
  final ValueChanged<String> onApprove;
  final ValueChanged<String> onRemove;

  const _PeopleSheet({
    required this.speakers,
    required this.listeners,
    required this.canManage,
    required this.onApprove,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget personTile(dynamic person, {required bool isSpeaker}) {
      final userId = person.userId as String;
      final name = person.name as String;

      return ListTile(
        leading: CircleAvatar(
          child: Text(
            name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?',
          ),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          isSpeaker ? 'Speaking' : 'Listening',
          style: theme.textTheme.bodySmall,
        ),
        trailing: canManage
            ? PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'approve') {
                    onApprove(userId);
                  } else if (action == 'remove') {
                    onRemove(userId);
                  }
                },
                itemBuilder: (context) => [
                  if (!isSpeaker)
                    const PopupMenuItem(
                      value: 'approve',
                      child: Text('Approve to speak'),
                    ),
                  if (isSpeaker)
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Move to listeners'),
                    ),
                ],
              )
            : null,
      );
    }

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.65,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                'People in Circle',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),

              if (speakers.isNotEmpty) ...[
                Text(
                  'SPEAKING · ${speakers.length}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                ...speakers.map(
                  (person) => personTile(person, isSpeaker: true),
                ),
                const SizedBox(height: 20),
              ],

              Text(
                'LISTENING · ${listeners.length}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),

              if (listeners.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: Text('No listeners yet.')),
                )
              else
                ...listeners.map(
                  (person) => personTile(person, isSpeaker: false),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CircleGravityCard extends StatelessWidget {
  final CircleGravityPrompt prompt;
  final VoidCallback onClaim;

  const _CircleGravityCard({required this.prompt, required this.onClaim});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  prompt.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(prompt.message),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onClaim,
            icon: const Icon(Icons.favorite_rounded),
            label: Text(prompt.actionLabel),
          ),
        ],
      ),
    );
  }
}

class _RoomHeader extends StatelessWidget {
  final String title;
  final int speakerCount;
  final int listenerCount;

  const _RoomHeader({
    required this.title,
    required this.speakerCount,
    required this.listenerCount,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [scheme.primaryContainer, scheme.secondaryContainer],
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 31,
            backgroundColor: scheme.surface,
            child: Icon(
              Icons.graphic_eq_rounded,
              size: 32,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '$speakerCount speaking  •  '
                  '$listenerCount listening',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionLabel({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _EmptyStage extends StatelessWidget {
  const _EmptyStage();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.mic_none_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'The stage is quiet. '
                'Listeners can raise their hand to speak.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeakerAvatar extends StatelessWidget {
  final VoiceRoomParticipant participant;

  const _SpeakerAvatar({required this.participant});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 82,
      child: Column(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 31,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  participant.name.isEmpty
                      ? '?'
                      : participant.name[0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: participant.muted
                      ? scheme.surfaceContainerHighest
                      : scheme.primary,
                  child: Icon(
                    participant.muted
                        ? Icons.mic_off_rounded
                        : Icons.mic_rounded,
                    size: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            participant.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ChatMessage extends StatelessWidget {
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
              message.userName.isEmpty
                  ? '?'
                  : message.userName[0].toUpperCase(),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                color: mine
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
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
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: message.reactions.entries.map((entry) {
                        final count = entry.value.length;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onReaction(entry.key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: scheme.surface,
                            ),
                            child: Text(
                              '${entry.key} $count',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 3),
                  Align(
                    alignment: Alignment.centerRight,
                    child: PopupMenuButton<String>(
                      tooltip: 'React',
                      onSelected: onReaction,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: '❤️', child: Text('❤️  Like')),
                        PopupMenuItem(value: '👏', child: Text('👏  Applause')),
                        PopupMenuItem(value: '😂', child: Text('😂  Funny')),
                        PopupMenuItem(value: '🔥', child: Text('🔥  Fire')),
                        PopupMenuItem(
                          value: '🎉',
                          child: Text('🎉  Celebrate'),
                        ),
                      ],
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.add_reaction_outlined, size: 20),
                      ),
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

class _BottomControls extends StatelessWidget {
  final VoiceRoomParticipant? participant;
  final bool chatOpen;
  final VoidCallback onMute;
  final VoidCallback onRaise;
  final VoidCallback onChat;
  final ValueChanged<String> onReaction;

  const _BottomControls({
    required this.participant,
    required this.chatOpen,
    required this.onMute,
    required this.onRaise,
    required this.onChat,
    required this.onReaction,
  });

  @override
  Widget build(BuildContext context) {
    final isSpeaker =
        participant?.role == VoiceRoomRole.speaker ||
        participant?.role == VoiceRoomRole.owner ||
        participant?.role == VoiceRoomRole.admin;

    final muted = participant?.muted ?? true;
    final handRaised = participant?.handRaised ?? false;

    return Material(
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: isSpeaker ? onMute : onRaise,
                  icon: Icon(
                    isSpeaker
                        ? (muted ? Icons.mic_off_rounded : Icons.mic_rounded)
                        : (handRaised
                              ? Icons.pan_tool_rounded
                              : Icons.pan_tool_outlined),
                  ),
                  label: Text(
                    isSpeaker
                        ? (muted ? 'Unmute' : 'Mute')
                        : (handRaised ? 'Hand raised' : 'Raise hand'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Circle chat',
                onPressed: onChat,
                icon: Icon(
                  chatOpen ? Icons.forum_rounded : Icons.forum_outlined,
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                tooltip: 'React',
                onSelected: onReaction,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: '❤️', child: Text('❤️  Like')),
                  PopupMenuItem(value: '👏', child: Text('👏  Applause')),
                  PopupMenuItem(value: '😂', child: Text('😂  Funny')),
                  PopupMenuItem(value: '🔥', child: Text('🔥  Fire')),
                  PopupMenuItem(value: '🎉', child: Text('🎉  Celebrate')),
                ],
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.emoji_emotions_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageComposer extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;

  const _MessageComposer({required this.controller, required this.onSend});

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Say something to the Circle…',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: (_) => onSend(),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                onPressed: onSend,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ignore: unused_element
