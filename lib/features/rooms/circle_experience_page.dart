import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/circle_governance.dart';
import '../../core/models/circle_membership.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/circle_governance_service.dart';
import '../../core/services/firebase_message_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/services/voice_room_service.dart';
import '../chat/chat_page.dart';
import '../profile/profile_page.dart';
import 'circle_management_page.dart';
import 'circle_story_page.dart';

class CircleExperiencePage extends StatefulWidget {
  final String roomId;
  const CircleExperiencePage({super.key, required this.roomId});

  @override
  State<CircleExperiencePage> createState() => _CircleExperiencePageState();
}

class _CircleExperiencePageState extends State<CircleExperiencePage> {
  final VoiceRoomService service = VoiceRoomService.instance;
  final CircleGovernanceService governance = CircleGovernanceService.instance;
  final FirebaseMessageService messages = FirebaseMessageService.instance;
  final TextEditingController chatController = TextEditingController();
  final TextEditingController dmController = TextEditingController();

  bool _minimizedDm = false;
  String? _dmConversationId;
  String? _dmName;
  String _selectedReaction = '❤️';

  String get userId => AppRepository.currentUserId;
  String get userName => 'You';

  VoiceRoom? get room => service.find(widget.roomId);
  VoiceRoomParticipant? get me => service.participant(widget.roomId, userId);

  @override
  void initState() {
    super.initState();
    service.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final current = room;
      if (current?.status == VoiceRoomStatus.live) {
        service.joinAsListener(
          roomId: widget.roomId,
          userId: userId,
          userName: userName,
        );
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    final current = room;
    if (current?.status == VoiceRoomStatus.live) {
      service.leave(roomId: widget.roomId, userId: userId);
    }
    chatController.dispose();
    dmController.dispose();
    super.dispose();
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  void sendMessage() {
    final text = chatController.text.trim();
    if (text.isEmpty) {
      return;
    }
    service.addMessage(
      roomId: widget.roomId,
      userId: userId,
      userName: userName,
      text: text,
    );
    chatController.clear();
    refresh();
  }

  void toggleMute() {
    service.toggleMute(roomId: widget.roomId, userId: userId);
    refresh();
  }

  void raiseHand() {
    service.requestToSpeak(
      roomId: widget.roomId,
      userId: userId,
      userName: userName,
    );
    refresh();
  }

  void react(String emoji) {
    _selectedReaction = emoji;
    final items = service.messages(widget.roomId);
    if (items.isNotEmpty) {
      service.addReaction(
        roomId: widget.roomId,
        messageId: items.last.id,
        userId: userId,
        emoji: emoji,
      );
    }
    refresh();
  }

  Future<void> _openStory({
    String? targetId,
    String? targetName,
    CircleMembership? membership,
    bool own = false,
  }) async {
    final current = room;
    if (current == null) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CircleStoryPage(
          roomId: current.id,
          roomName: current.title,
          userId: targetId ?? userId,
          userName: targetName ?? userName,
          membership:
              membership ?? service.membership(current.id, targetId ?? userId),
          isOwnStory: own,
        ),
      ),
    );
    refresh();
  }

  void _claimPlace() {
    final current = room;
    if (current == null) {
      return;
    }
    final claimed = service.claimYourPlace(
      roomId: current.id,
      userId: userId,
      userName: userName,
    );
    if (claimed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your place in this Circle is now yours.'),
        ),
      );
      refresh();
    }
  }

  void _openPrivateDm() {
    final conversations = AppRepository.instance
        .getConversations()
        .where((item) => item.unreadCount > 0)
        .toList();
    if (conversations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No unread private DMs right now.')),
      );
      return;
    }
    final conversation = conversations.first;
    setState(() {
      _dmConversationId = conversation.id;
      _dmName = conversation.personName;
      _minimizedDm = false;
    });
  }

  Future<void> _sendDm() async {
    final conversationId = _dmConversationId;
    if (conversationId == null) {
      return;
    }
    final text = dmController.text.trim();
    if (text.isEmpty) {
      return;
    }
    final prefix = 'conversation-';
    final target = conversationId.startsWith(prefix)
        ? conversationId.substring(prefix.length)
        : conversationId;
    await messages.sendMessage(
      conversationId: conversationId,
      toUserId: target,
      text: text,
    );
    dmController.clear();
    refresh();
  }

  Future<void> _participantSheet(VoiceRoomParticipant person) async {
    final current = room;
    if (current == null) {
      return;
    }
    final authority = governance.authority(
      roomId: current.id,
      userId: person.userId,
    );
    final actorAuthority = governance.authority(
      roomId: current.id,
      userId: userId,
    );
    final canSession = governance.canSessionModerate(
      roomId: current.id,
      userId: userId,
    );
    final canPermanent = governance.canManagePermanentModeration(
      roomId: current.id,
      userId: userId,
    );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  child: Text(
                    person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                  ),
                ),
                title: Text(
                  person.name,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('${authority.name} • ${person.role.name}'),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('View Profile'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ProfilePage(
                        editable: false,
                        profileUserId: person.userId,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_stories_outlined),
                title: const Text('Circle Story'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _openStory(
                    targetId: person.userId,
                    targetName: person.name,
                    membership: service.membership(current.id, person.userId),
                  );
                },
              ),
              if (canSession &&
                  person.userId != userId &&
                  actorAuthority != CircleAuthority.normal) ...[
                if (person.role == VoiceRoomRole.listener)
                  ListTile(
                    leading: const Icon(Icons.mic_rounded),
                    title: const Text('Approve to speak'),
                    onTap: () {
                      service.canApproveParticipant(
                        roomId: current.id,
                        actorId: userId,
                        targetUserId: person.userId,
                      );
                      service.approveSpeaker(
                        roomId: current.id,
                        userId: person.userId,
                      );
                      Navigator.pop(sheetContext);
                      refresh();
                    },
                  ),
                if (person.role == VoiceRoomRole.speaker)
                  ListTile(
                    leading: const Icon(Icons.headphones_rounded),
                    title: const Text('Move to listeners'),
                    onTap: () {
                      service.moderateMoveToListener(
                        roomId: current.id,
                        actorId: userId,
                        targetUserId: person.userId,
                      );
                      Navigator.pop(sheetContext);
                      refresh();
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.person_remove_alt_1_rounded),
                  title: const Text('Remove from session'),
                  onTap: () {
                    service.moderateRemoveParticipant(
                      roomId: current.id,
                      actorId: userId,
                      targetUserId: person.userId,
                    );
                    Navigator.pop(sheetContext);
                    refresh();
                  },
                ),
              ],
              if (canPermanent &&
                  person.userId != userId &&
                  authority != CircleAuthority.owner &&
                  authority != CircleAuthority.admin) ...[
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: Text(
                    authority == CircleAuthority.callMod
                        ? 'Remove Call Mod'
                        : 'Assign Call Mod',
                  ),
                  onTap: () {
                    if (authority == CircleAuthority.callMod) {
                      governance.removeCallMod(
                        roomId: current.id,
                        actorId: userId,
                        targetUserId: person.userId,
                      );
                    } else {
                      governance.assignCallMod(
                        roomId: current.id,
                        actorId: userId,
                        targetUserId: person.userId,
                      );
                    }
                    Navigator.pop(sheetContext);
                    refresh();
                  },
                ),
              ],
              if (canPermanent &&
                  person.userId != userId &&
                  authority != CircleAuthority.owner) ...[
                ListTile(
                  leading: const Icon(Icons.block_outlined),
                  title: const Text('Ban from Circle'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final reason = await _reasonDialog(
                      'Ban ${person.name}',
                      'Reason for the Circle ban',
                    );
                    if (reason == null) {
                      return;
                    }
                    governance.ban(
                      roomId: current.id,
                      targetUserId: person.userId,
                      targetUserName: person.name,
                      actorId: userId,
                      actorName: userName,
                      reason: reason,
                    );
                    refresh();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.lock_person_outlined),
                  title: const Text('Revoke participation'),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    final reason = await _reasonDialog(
                      'Revoke ${person.name}',
                      'Reason for the restriction',
                    );
                    if (reason == null) {
                      return;
                    }
                    governance.revoke(
                      roomId: current.id,
                      targetUserId: person.userId,
                      targetUserName: person.name,
                      actorId: userId,
                      actorName: userName,
                      reason: reason,
                    );
                    refresh();
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final reason = await _reasonDialog(
                    'Report ${person.name}',
                    'Use a DUDIVO safety reason',
                  );
                  if (reason == null) {
                    return;
                  }
                  try {
                    await SafetyService.instance.reportCircleUser(
                      userId: userId,
                      reportedUserId: person.userId,
                      reason: reason,
                      roomId: current.id,
                      roomName: current.title,
                    );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Report submitted.')),
                      );
                    }
                  } catch (_) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Unable to submit report.'),
                        ),
                      );
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.block),
                title: const Text('Block'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  SafetyService.instance.block(userId, person.userId);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('User blocked.')),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _reasonDialog(String title, String hint) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text.trim().isEmpty ? null : controller.text.trim(),
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _showStoryPrivacy() async {
    await _openStory(
      own: true,
      membership: service.membership(widget.roomId, userId),
    );
  }

  Future<void> _showMore() async {
    final current = room;
    if (current == null) {
      return;
    }
    final permanent = governance.canManagePermanentModeration(
      roomId: current.id,
      userId: userId,
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.auto_stories_outlined),
              title: const Text('Circle Story'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openStory(own: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Safety & moderation'),
              subtitle: const Text('Reports, blocks and session controls'),
            ),
            if (permanent)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: const Text('Circle Management'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CircleManagementPage(
                        roomId: current.id,
                        roomName: current.title,
                        actorId: userId,
                        actorName: userName,
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.exit_to_app_rounded),
              title: const Text('Leave Circle'),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = room;
    if (current == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final people = service.participants(current.id);
    final speakers = people
        .where((p) => p.role != VoiceRoomRole.listener)
        .toList();
    final listeners = people
        .where((p) => p.role == VoiceRoomRole.listener)
        .toList();
    final chat = service.messages(current.id);
    final membership = service.membership(current.id, userId);
    final gravity = service.circleGravityPrompt(
      roomId: current.id,
      userId: userId,
      circleName: current.title,
    );
    final live = current.status == VoiceRoomStatus.live;
    final dmUnread = AppRepository.instance
        .getConversations()
        .where((c) => c.unreadCount > 0)
        .length;

    return AnimatedBuilder(
      animation: Listenable.merge(const <Listenable>[]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primaryContainer,
                ),
                child: Icon(
                  Icons.circle,
                  color: Theme.of(context).colorScheme.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  current.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          actions: [
            if (dmUnread > 0)
              IconButton(
                tooltip: 'Private DM',
                onPressed: _openPrivateDm,
                icon: Badge(
                  label: Text(dmUnread.toString()),
                  child: const Icon(Icons.chat_bubble_outline_rounded),
                ),
              ),
            IconButton(
              tooltip: 'Circle options',
              onPressed: _showMore,
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ],
        ),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 210),
              children: [
                _IdentityCard(
                  room: current,
                  live: live,
                  membership: membership,
                ),
                if (gravity.eligible) ...[
                  const SizedBox(height: 12),
                  _FeatureCard(
                    icon: Icons.auto_awesome_rounded,
                    title: gravity.title,
                    text: gravity.message,
                    action: 'CLAIM YOUR PLACE',
                    onTap: _claimPlace,
                  ),
                ],
                const SizedBox(height: 14),
                _AtmosphereCard(
                  live: live,
                  speakers: speakers.length,
                  listeners: listeners.length,
                ),
                const SizedBox(height: 18),
                if (live) ...[
                  _SectionTitle(
                    title: 'LIVE VOICE',
                    icon: Icons.graphic_eq_rounded,
                  ),
                  const SizedBox(height: 10),
                  _SpeakerPanel(people: speakers, onTap: _participantSheet),
                  const SizedBox(height: 16),
                  _SectionTitle(
                    title: 'AROUND THE CIRCLE',
                    icon: Icons.groups_2_outlined,
                  ),
                  const SizedBox(height: 10),
                  _ListenerStrip(people: listeners, onTap: _participantSheet),
                  const SizedBox(height: 18),
                ],
                _SectionTitle(
                  title: 'PUBLIC CONVERSATION',
                  icon: Icons.forum_outlined,
                ),
                const SizedBox(height: 10),
                if (chat.isEmpty)
                  const _SoftEmpty(
                    text:
                        'The conversation is open. Say something when it feels natural.',
                  )
                else
                  ...chat.map(
                    (message) => _PublicMessage(
                      message: message,
                      mine: message.userId == userId,
                    ),
                  ),
                const SizedBox(height: 18),
                _SectionTitle(
                  title: 'CIRCLE STORY',
                  icon: Icons.auto_stories_outlined,
                ),
                const SizedBox(height: 10),
                _StoryPreview(membership: membership, onTap: _showStoryPrivacy),
                const SizedBox(height: 18),
                if (live &&
                    governance.canSessionModerate(
                      roomId: current.id,
                      userId: userId,
                    ))
                  _FeatureCard(
                    icon: Icons.shield_outlined,
                    title: 'Session moderation',
                    text:
                        'Call Mods can manage raised hands, speaker movement and session participation. Their authority ends with the session.',
                    action: 'OPEN PEOPLE',
                    onTap: () => _openPeople(people),
                  ),
                if (governance.canManagePermanentModeration(
                  roomId: current.id,
                  userId: userId,
                )) ...[
                  const SizedBox(height: 12),
                  _FeatureCard(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Circle Team',
                    text:
                        'Owner and Admin controls cover permanent moderation, bans, revokes, appeals and moderation history.',
                    action: 'MANAGE CIRCLE',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CircleManagementPage(
                          roomId: current.id,
                          roomName: current.title,
                          actorId: userId,
                          actorName: userName,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (_dmConversationId != null)
              _DmOverlay(
                name: _dmName ?? 'Private message',
                minimized: _minimizedDm,
                controller: dmController,
                onMinimize: () => setState(() => _minimizedDm = !_minimizedDm),
                onClose: () => setState(() => _dmConversationId = null),
                onSend: _sendDm,
                onOpen: () {
                  final id = _dmConversationId;
                  if (id == null) {
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatPage(
                        conversationId: id,
                        title: _dmName ?? 'Chat',
                      ),
                    ),
                  );
                },
              ),
            if (live)
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: _LiveControls(
                  me: me,
                  reaction: _selectedReaction,
                  onMute: toggleMute,
                  onRaise: raiseHand,
                  onReaction: react,
                  controller: chatController,
                  onSend: sendMessage,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openPeople(List<VoiceRoomParticipant> people) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text(
                'PEOPLE IN CIRCLE',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              ...people.map(
                (person) => ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                    ),
                  ),
                  title: Text(person.name),
                  subtitle: Text(person.role.name),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _participantSheet(person);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  final VoiceRoom room;
  final bool live;
  final CircleMembership? membership;
  const _IdentityCard({
    required this.room,
    required this.live,
    required this.membership,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final level = membership?.levelLabel ?? 'Visitor';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: .14),
            scheme.secondary.withValues(alpha: .07),
            scheme.surface,
          ],
        ),
        border: Border.all(color: scheme.primary.withValues(alpha: .13)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer,
                ),
                child: Icon(Icons.circle, size: 34, color: scheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.title,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Circle • $level',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  color: live
                      ? scheme.primary.withValues(alpha: .12)
                      : scheme.surfaceContainerHighest,
                ),
                child: Text(
                  live ? 'LIVE' : 'OFFLINE',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: live ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (room.description.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(room.description, style: const TextStyle(height: 1.4)),
          ],
          const SizedBox(height: 16),
          const Text(
            'A place can stay meaningful even when nobody is speaking.',
            style: TextStyle(fontWeight: FontWeight.w700, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _AtmosphereCard extends StatelessWidget {
  final bool live;
  final int speakers;
  final int listeners;
  const _AtmosphereCard({
    required this.live,
    required this.speakers,
    required this.listeners,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Icon(live ? Icons.graphic_eq_rounded : Icons.nights_stay_outlined),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              live
                  ? '$speakers speaking • $listeners listening • the Circle is alive now'
                  : 'Quiet right now • the Circle is still here for the next conversation',
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final String action;
  final VoidCallback onTap;
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.action,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: scheme.primary.withValues(alpha: .06),
        border: Border.all(color: scheme.primary.withValues(alpha: .10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 5),
                Text(text, style: const TextStyle(height: 1.3)),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onTap,
                  child: Text(
                    action,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle({required this.title, required this.icon});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20),
      const SizedBox(width: 8),
      Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w900,
          letterSpacing: .3,
        ),
      ),
    ],
  );
}

class _SpeakerPanel extends StatelessWidget {
  final List<VoiceRoomParticipant> people;
  final ValueChanged<VoiceRoomParticipant> onTap;

  const _SpeakerPanel({required this.people, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return const _SoftEmpty(
        text: 'The stage is quiet. Raise your hand when you want to speak.',
      );
    }

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: people
          .map((person) {
            return GestureDetector(
              onTap: () => onTap(person),
              child: SizedBox(
                width: 78,
                child: Column(
                  children: [
                    Stack(
                      children: [
                        CircleAvatar(
                          radius: 29,
                          child: Text(
                            person.name.isEmpty
                                ? '?'
                                : person.name[0].toUpperCase(),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 10,
                            child: Icon(
                              person.muted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              size: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}

class _ListenerStrip extends StatelessWidget {
  final List<VoiceRoomParticipant> people;
  final ValueChanged<VoiceRoomParticipant> onTap;
  const _ListenerStrip({required this.people, required this.onTap});
  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return const _SoftEmpty(text: 'Nobody is listening yet.');
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: people
          .map(
            (p) => ActionChip(
              avatar: const Icon(Icons.person_outline, size: 17),
              label: Text(p.name),
              onPressed: () => onTap(p),
            ),
          )
          .toList(),
    );
  }
}

class _PublicMessage extends StatelessWidget {
  final VoiceRoomChatMessage message;
  final bool mine;
  const _PublicMessage({required this.message, required this.mine});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: mine
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 15,
              child: Text(
                message.userName.isEmpty
                    ? '?'
                    : message.userName[0].toUpperCase(),
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.userName,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(message.text),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryPreview extends StatelessWidget {
  final CircleMembership? membership;
  final VoidCallback onTap;
  const _StoryPreview({required this.membership, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final items = membership?.visibleStory ?? const <CircleStoryMilestone>[];
    return Material(
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: .55),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.auto_stories_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  items.isEmpty
                      ? 'Your Circle Story starts with discovery.'
                      : '${items.length} meaningful moments in this Circle',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoftEmpty extends StatelessWidget {
  final String text;
  const _SoftEmpty({required this.text});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: Theme.of(
        context,
      ).colorScheme.surfaceContainerHighest.withValues(alpha: .45),
    ),
    child: Text(text, style: const TextStyle(height: 1.35)),
  );
}

class _LiveControls extends StatelessWidget {
  final VoiceRoomParticipant? me;
  final String reaction;
  final VoidCallback onMute;
  final VoidCallback onRaise;
  final ValueChanged<String> onReaction;
  final TextEditingController controller;
  final VoidCallback onSend;
  const _LiveControls({
    required this.me,
    required this.reaction,
    required this.onMute,
    required this.onRaise,
    required this.onReaction,
    required this.controller,
    required this.onSend,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 12,
      borderRadius: BorderRadius.circular(24),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              IconButton.filled(
                onPressed: onMute,
                icon: Icon(
                  me?.muted == true ? Icons.mic_off_rounded : Icons.mic_rounded,
                ),
              ),
              IconButton(
                onPressed: onRaise,
                icon: const Icon(Icons.pan_tool_outlined),
              ),
              PopupMenuButton<String>(
                onSelected: onReaction,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: '❤️', child: Text('❤️')),
                  PopupMenuItem(value: '👏', child: Text('👏')),
                  PopupMenuItem(value: '😂', child: Text('😂')),
                  PopupMenuItem(value: '✨', child: Text('✨')),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(reaction, style: const TextStyle(fontSize: 20)),
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => onSend(),
                  decoration: InputDecoration(
                    hintText: 'Say something...',
                    isDense: true,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              IconButton(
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

class _DmOverlay extends StatelessWidget {
  final String name;
  final bool minimized;
  final TextEditingController controller;
  final VoidCallback onMinimize;
  final VoidCallback onClose;
  final VoidCallback onSend;
  final VoidCallback onOpen;
  const _DmOverlay({
    required this.name,
    required this.minimized,
    required this.controller,
    required this.onMinimize,
    required this.onClose,
    required this.onSend,
    required this.onOpen,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: 14,
      right: 14,
      top: 12,
      child: Material(
        color: scheme.surface.withValues(alpha: .96),
        elevation: 16,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: minimized
              ? Row(
                  children: [
                    const Icon(Icons.lock_outline),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Private DM from $name',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: onMinimize,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                    ),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.lock_outline, size: 19),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                        IconButton(
                          onPressed: onMinimize,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        IconButton(
                          onPressed: onClose,
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const Text(
                      'Private conversation • your Circle stays active underneath',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: controller,
                            decoration: InputDecoration(
                              hintText: 'Reply privately...',
                              isDense: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: onSend,
                          icon: const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: onOpen,
                        child: const Text('Open full DM'),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
