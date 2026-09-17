import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/widgets/dudivo_reaction_picker.dart';
import '../../core/widgets/dudivo_reaction_bar.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/circle_membership.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/voice_room_service.dart';
import '../../core/services/circle_voice_service.dart';

import '../../core/models/circle_governance.dart';
import '../../core/services/circle_governance_service.dart';
import 'widgets/circle_user_action_sheet.dart';
import 'widgets/circle_unread_chat_overlay.dart';
import '../../core/services/circle_batch5_runtime.dart';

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
  int _circleUnreadChatCount = 0;

  void _recordIncomingCircleChat({required String senderId}) {
    if (!mounted || chatOpen || senderId == currentUserId) {
      return;
    }

    setState(() {
      _circleUnreadChatCount += 1;
    });
  }

  void _openCircleChat() {
    if (!mounted) return;

    setState(() {
      chatOpen = true;
      _circleUnreadChatCount = 0;
    });
  }

  final service = VoiceRoomService.instance;
  final governance = CircleGovernanceService.instance;

  late final CircleVoiceService _circleVoice;
  StreamSubscription<dynamic>? _circleChangesSubscription;
  bool _circleVoiceConnected = false;
  final messageController = TextEditingController();
  final scrollController = ScrollController();

  final Set<String> _seenCircleMessageIds = <String>{};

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

  void requestCircleMembership() {
    final requested = service.requestMembership(
      roomId: widget.roomId,
      userId: currentUserId,
      userName: currentUserName,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          requested
              ? 'Membership request sent.'
              : 'Your membership request could not be sent.',
        ),
      ),
    );

    refresh();
  }

  void claimInvitedPlace() {
    final claimed = service.claimInvitedPlace(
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
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final userId = currentUserId;
        if (userId.isNotEmpty) {
          await CircleBatch5Runtime.instance.recordDiscovery(
            roomId: widget.roomId,
            userId: userId,
          );
        }
      } catch (_) {
        // Discovery history must never prevent entering a Circle.
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final userId = currentUserId;

        if (userId.isNotEmpty) {
          service.startCirclePresence(
            roomId: widget.roomId,
            userId: userId,
            userName: currentUserName,
          );
        }
      } catch (_) {
        // Presence tracking must never prevent Circle entry.
      }
    });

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

    _circleVoice = CircleVoiceService(
      roomId: widget.roomId,
      userId: currentUserId,
    );

    _circleVoice.onPeerStateChanged = (peerId, state) {
      if (!mounted) return;

      setState(() {
        _circleVoiceConnected = state.name == 'connected';
      });
    };

    _circleChangesSubscription = service.changes.listen((changedRoomId) {
      if (changedRoomId != widget.roomId || !mounted) {
        return;
      }

      unawaited(_circleVoice.synchronize(service.participants(widget.roomId)));

      setState(() {});
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _circleVoice.start();

      if (!mounted) return;

      await _circleVoice.synchronize(service.participants(widget.roomId));
    });
  }

  @override
  void dispose() {
    final userId = currentUserId;

    if (userId.isNotEmpty) {
      unawaited(
        service.endCirclePresence(roomId: widget.roomId, userId: userId),
      );
    }

    _circleChangesSubscription?.cancel();
    unawaited(_circleVoice.dispose());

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

    final participant = service.participant(widget.roomId, currentUserId);

    if (participant != null) {
      unawaited(_circleVoice.setMicrophoneMuted(participant.muted));
    }

    refresh();
  }

  Future<void> _leaveCircle() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave Circle?'),
        content: const Text(
          'You can return to this Circle later while it is still live.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (shouldLeave != true || !mounted) return;

    service.leave(roomId: widget.roomId, userId: currentUserId);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _closeCircle() async {
    if (!viewerIsOwner && !isOwnerOrCoOwner) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Only the Circle owner or an authorized admin can end it.',
          ),
        ),
      );
      return;
    }

    final shouldClose = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.stop_circle_outlined),
        title: const Text('End Circle?'),
        content: const Text(
          'This will end the live Circle for everyone. The Circle identity and '
          'relationships remain available, but this live session will close.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.stop_circle_rounded),
            label: const Text('End Circle'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );

    if (shouldClose != true || !mounted) return;

    final closed = service.closeCircle(
      roomId: widget.roomId,
      userId: currentUserId,
    );

    if (!closed) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to end this Circle.')),
        );
      }
      return;
    }

    try {
      await service.closeCircleRemotely(widget.roomId);
    } catch (_) {
      // Local closure already succeeded. Remote synchronization can recover
      // through the existing Firebase room lifecycle.
    }

    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Circle ended.')));

    Navigator.of(context).pop();
  }

  Future<void> _showCircleMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('Circle info'),
                  subtitle: Text(
                    widget.subtitle?.trim().isNotEmpty == true
                        ? widget.subtitle!
                        : 'Live Circle conversation',
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.exit_to_app_rounded),
                  title: const Text('Leave Circle'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _leaveCircle();
                  },
                ),
                if (viewerIsOwner || isOwnerOrCoOwner)
                  ListTile(
                    leading: const Icon(
                      Icons.stop_circle_outlined,
                      color: Colors.red,
                    ),
                    title: const Text(
                      'End Circle',
                      style: TextStyle(color: Colors.red),
                    ),
                    subtitle: const Text('Ends the live session for everyone'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _closeCircle();
                    },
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
    final theme = Theme.of(context);
    final gravity = circleGravity;
    final people = service.participants(widget.roomId);

    final panel = people
        .where(
          (person) =>
              person.role == VoiceRoomRole.owner ||
              person.role == VoiceRoomRole.admin ||
              person.role == VoiceRoomRole.callMod ||
              person.role == VoiceRoomRole.speaker,
        )
        .toList();

    final listeners = people
        .where((person) => person.role == VoiceRoomRole.listener)
        .toList();

    final messages = service.messages(widget.roomId);

    for (final message in messages) {
      if (_seenCircleMessageIds.add(message.id) &&
          message.userId != currentUserId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _recordIncomingCircleChat(senderId: message.userId);
        });
      }
    }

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
            tooltip: 'Circle options',
            onPressed: _showCircleMenu,
            icon: const Icon(Icons.more_horiz_rounded),
          ),
          IconButton(
            tooltip: 'People in Circle',
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => _PeopleSheet(
                  speakers: panel,
                  listeners: listeners,
                  currentUserId: currentUserId,
                  canManage: canManageCircle,
                  canSessionModerate: (userId) => governance.canSessionModerate(
                    roomId: widget.roomId,
                    userId: userId,
                  ),
                  authorityOf: authorityOf,
                  onApprove: (userId) {
                    final approved = service.canApproveParticipant(
                      roomId: widget.roomId,
                      actorId: currentUserId,
                      targetUserId: userId,
                    );

                    if (approved) {
                      service.approveSpeaker(
                        roomId: widget.roomId,
                        userId: userId,
                      );
                    }

                    Navigator.pop(context);
                    refresh();
                  },
                  onMoveToListeners: (userId) {
                    service.moderateMoveToListener(
                      roomId: widget.roomId,
                      actorId: currentUserId,
                      targetUserId: userId,
                    );
                    Navigator.pop(context);
                    refresh();
                  },
                  onRemoveParticipant: (userId) {
                    service.moderateRemoveParticipant(
                      roomId: widget.roomId,
                      actorId: currentUserId,
                      targetUserId: userId,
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
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            gravity.message,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: claimYourPlace,
                          child: const Text('Claim'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _RoomHeader(
                title: widget.title,
                speakerCount: panel.length,
                listenerCount: listeners.length,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    _circleVoiceConnected
                        ? Icons.graphic_eq_rounded
                        : Icons.hearing_rounded,
                    size: 16,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _circleVoiceConnected
                        ? 'Live audio connected'
                        : 'Live audio connecting…',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              if (widget.subtitle?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Text(widget.subtitle!, style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 24),
              const _SectionLabel(icon: Icons.mic_rounded, title: 'Panel'),
              const SizedBox(height: 12),
              if (panel.isEmpty)
                const _EmptyStage()
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 14,
                  children: panel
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
                                    service.moderateMoveToListener(
                                      roomId: widget.roomId,
                                      actorId: currentUserId,
                                      targetUserId: person.userId,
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
                                targetOnPanel: false,
                              ),
                            );
                          },
                          child: Chip(
                            avatar: const Icon(Icons.person_rounded, size: 18),
                            label: Text(person.name),
                          ),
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
                if (!chatOpen && _circleUnreadChatCount > 0)
                  Positioned(
                    right: 16,
                    bottom: 88,
                    child: CircleUnreadChatOverlay(
                      unreadCount: _circleUnreadChatCount,
                      onTap: _openCircleChat,
                    ),
                  ),

                _CircleMembershipAction(
                  service: service,
                  roomId: widget.roomId,
                  userId: currentUserId,
                  onRequest: requestCircleMembership,
                  onClaimInvite: claimInvitedPlace,
                  onClaimGravity: claimYourPlace,
                ),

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

class _CircleMembershipAction extends StatelessWidget {
  final VoiceRoomService service;
  final String roomId;
  final String userId;
  final VoidCallback onRequest;
  final VoidCallback onClaimInvite;
  final VoidCallback onClaimGravity;

  const _CircleMembershipAction({
    required this.service,
    required this.roomId,
    required this.userId,
    required this.onRequest,
    required this.onClaimInvite,
    required this.onClaimGravity,
  });

  @override
  Widget build(BuildContext context) {
    final room = service.find(roomId);

    if (room == null || room.isPrivate) {
      return const SizedBox.shrink();
    }

    final membership = service.membership(roomId, userId);

    if (membership?.isMember == true || membership?.isCircleTeam == true) {
      return const SizedBox.shrink();
    }

    final invited = service.hasCircleInvitation(roomId: roomId, userId: userId);

    if (invited) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: onClaimInvite,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: const Text(
              'CLAIM YOUR PLACE ✨',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      );
    }

    if (room.membershipMode == CircleMembershipMode.gravityAndRequests &&
        !service.hasPendingMembershipRequest(roomId: roomId, userId: userId)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton.icon(
            onPressed: onRequest,
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text(
              'Request Membership',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      );
    }

    if (room.membershipMode == CircleMembershipMode.gravityAndRequests &&
        service.hasPendingMembershipRequest(roomId: roomId, userId: userId)) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: Center(
            child: Text(
              'Membership request pending',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }

    if (service.shouldOfferClaimYourPlace(roomId: roomId, userId: userId)) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: onClaimGravity,
            icon: const Icon(Icons.auto_awesome_rounded),
            label: const Text(
              'CLAIM YOUR PLACE ✨',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _PeopleSheet extends StatelessWidget {
  final List<VoiceRoomParticipant> speakers;
  final List<VoiceRoomParticipant> listeners;
  final String currentUserId;
  final bool canManage;
  final bool Function(String userId) canSessionModerate;
  final CircleAuthority Function(String userId) authorityOf;
  final ValueChanged<String> onApprove;
  final ValueChanged<String> onMoveToListeners;
  final ValueChanged<String> onRemoveParticipant;

  const _PeopleSheet({
    required this.speakers,
    required this.listeners,
    required this.currentUserId,
    required this.canManage,
    required this.canSessionModerate,
    required this.authorityOf,
    required this.onApprove,
    required this.onMoveToListeners,
    required this.onRemoveParticipant,
  });

  String _roleLabel(VoiceRoomParticipant person) {
    switch (person.role) {
      case VoiceRoomRole.owner:
        return 'Owner';
      case VoiceRoomRole.admin:
        return 'Admin';
      case VoiceRoomRole.callMod:
        return 'Call Moderator';
      case VoiceRoomRole.speaker:
        return 'Speaker';
      case VoiceRoomRole.listener:
        return 'Listener';
    }
  }

  bool _canModerateTarget(VoiceRoomParticipant person) {
    if (!canManage) return false;
    if (person.userId == currentUserId) return false;
    if (person.role == VoiceRoomRole.owner) return false;

    final actorAuthority = authorityOf(currentUserId);
    final targetAuthority = authorityOf(person.userId);

    if (targetAuthority == CircleAuthority.owner) {
      return false;
    }

    if (actorAuthority == CircleAuthority.owner) {
      return true;
    }

    if (actorAuthority == CircleAuthority.admin) {
      return targetAuthority != CircleAuthority.admin &&
          targetAuthority != CircleAuthority.owner;
    }

    return canSessionModerate(currentUserId) &&
        targetAuthority != CircleAuthority.owner &&
        targetAuthority != CircleAuthority.admin;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget personTile(VoiceRoomParticipant person, {required bool isSpeaker}) {
      final userId = person.userId;
      final name = person.name;
      final canModerate = _canModerateTarget(person);

      return ListTile(
        leading: CircleAvatar(
          child: Text(
            name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?',
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (person.userId == currentUserId)
              Text(
                'YOU',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
          ],
        ),
        subtitle: Text(
          '${_roleLabel(person)} • ${isSpeaker ? 'On stage' : 'Listening'}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: canModerate
            ? PopupMenuButton<String>(
                onSelected: (action) {
                  switch (action) {
                    case 'approve':
                      onApprove(userId);
                      break;
                    case 'move':
                      onMoveToListeners(userId);
                      break;
                    case 'remove':
                      onRemoveParticipant(userId);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  if (!isSpeaker)
                    const PopupMenuItem(
                      value: 'approve',
                      child: Row(
                        children: [
                          Icon(Icons.mic_rounded),
                          SizedBox(width: 10),
                          Text('Approve to speak'),
                        ],
                      ),
                    ),
                  if (isSpeaker && person.role != VoiceRoomRole.owner)
                    const PopupMenuItem(
                      value: 'move',
                      child: Row(
                        children: [
                          Icon(Icons.headphones_rounded),
                          SizedBox(width: 10),
                          Text('Move to listeners'),
                        ],
                      ),
                    ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'remove',
                    child: Row(
                      children: [
                        Icon(Icons.person_remove_alt_1_rounded),
                        SizedBox(width: 10),
                        Text('Remove from Circle'),
                      ],
                    ),
                  ),
                ],
              )
            : null,
      );
    }

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                children: [
                  const Icon(Icons.people_alt_rounded),
                  const SizedBox(width: 10),
                  Text(
                    'People in Circle',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${speakers.length + listeners.length}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                children: [
                  if (speakers.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                      child: Text(
                        'ON STAGE',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    ...speakers.map(
                      (person) => personTile(person, isSpeaker: true),
                    ),
                  ],
                  if (listeners.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                      child: Text(
                        'LISTENING',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    ...listeners.map(
                      (person) => personTile(person, isSpeaker: false),
                    ),
                  ],
                  if (speakers.isEmpty && listeners.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text('No one is in this Circle yet.'),
                      ),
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
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: DudivoReactionBar(
                          reactions: message.reactions,
                          currentUserId: AppRepository.currentUserId,
                          onReact: onReaction,
                        ),
                      ),
                      DudivoReactionTrigger(
                        hasReacted: message.reactions.values.any(
                          (list) => list.contains(AppRepository.currentUserId),
                        ),
                        onReact: onReaction,
                      ),
                    ],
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
              IconButton(
                tooltip: 'React',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      contentPadding: EdgeInsets.zero,
                      content: DudivoReactionPicker(
                        onReact: (emoji) {
                          Navigator.pop(context);
                          onReaction(emoji);
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.emoji_emotions_rounded),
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
