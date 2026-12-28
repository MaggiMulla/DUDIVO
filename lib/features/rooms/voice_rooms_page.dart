import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/voice_room.dart';
import '../../core/models/voice_room_membership.dart';
import '../../core/services/voice_room_service.dart';
import 'voice_room_page.dart';

class VoiceRoomsPage extends StatefulWidget {
  const VoiceRoomsPage({super.key});

  @override
  State<VoiceRoomsPage> createState() => _VoiceRoomsPageState();
}

class _VoiceRoomsPageState extends State<VoiceRoomsPage> {
  final VoiceRoomService _service = VoiceRoomService.instance;

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openRoom(VoiceRoom room) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(title: 'V.R', roomId: room.id),
      ),
    );

    _refresh();
  }

  Future<void> _createVoiceRoom() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    bool isPrivate = false;

    final result = await showModalBottomSheet<_VoiceRoomDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final scheme = Theme.of(context).colorScheme;

            return Padding(
              padding: EdgeInsets.only(
                top: 60,
                left: 12,
                right: 12,
                bottom: MediaQuery.of(context).viewInsets.bottom + 12,
              ),
              child: Material(
                borderRadius: BorderRadius.circular(30),
                color: scheme.surface,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 42,
                            height: 5,
                            decoration: BoxDecoration(
                              color: scheme.onSurface.withValues(alpha: .15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: scheme.primary.withValues(alpha: .12),
                                ),
                                child: Icon(
                                  Icons.graphic_eq_rounded,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Start a V.R',
                                      style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    SizedBox(height: 3),
                                    Text('Create a place for people to talk.'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),
                          TextField(
                            controller: titleController,
                            maxLength: 70,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'V.R name',
                              hintText: 'What are people talking about?',
                              prefixIcon: Icon(Icons.forum_outlined),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: descriptionController,
                            maxLength: 180,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Description',
                              hintText: 'Give people a reason to join...',
                              alignLabelWithHint: true,
                              prefixIcon: Icon(Icons.notes_rounded),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            value: isPrivate,
                            onChanged: (value) {
                              setSheetState(() => isPrivate = value);
                            },
                            secondary: Icon(
                              isPrivate
                                  ? Icons.lock_outline_rounded
                                  : Icons.public_rounded,
                            ),
                            title: Text(
                              isPrivate ? 'Private V.R' : 'Public V.R',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              isPrivate
                                  ? 'Only invited people should join.'
                                  : 'Anyone can discover and join.',
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: FilledButton.icon(
                              onPressed: () {
                                final title = titleController.text.trim();

                                if (title.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Give your V.R a name first.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                Navigator.of(context).pop(
                                  _VoiceRoomDraft(
                                    title: title,
                                    description: descriptionController.text
                                        .trim(),
                                    isPrivate: isPrivate,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_rounded),
                              label: const Text(
                                'Create V.R',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();

    if (result == null) return;

    final room = _service.create(
      title: result.title,
      description: result.description,
      hostId: AppRepository.currentUserId,
      hostName: AppRepository.instance.getUserName(AppRepository.currentUserId),
      isPrivate: result.isPrivate,
    );

    _refresh();

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(title: 'V.R', roomId: room.id),
      ),
    );

    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rooms = _service.liveRooms.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createVoiceRoom,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create V.R',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [scheme.primary, scheme.secondary],
                              ),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: .25),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.graphic_eq_rounded,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'V.Rs',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -.8,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text('Drop into conversations happening now'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: LinearGradient(
                            colors: [
                              scheme.primary.withValues(alpha: .12),
                              scheme.secondary.withValues(alpha: .08),
                            ],
                          ),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: .12),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.podcasts_rounded, size: 27),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Live V.Rs',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                  SizedBox(height: 3),
                                  Text(
                                    'Join as a listener, raise your hand, or become part of the Panel.',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Text(
                            rooms.isEmpty
                                ? 'No live V.Rs'
                                : '${rooms.length} live now',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.circle,
                            size: 10,
                            color: Colors.green.shade500,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green.shade600,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (rooms.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyVoiceRooms(onCreate: _createVoiceRoom),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
                  sliver: SliverList.builder(
                    itemCount: rooms.length,
                    itemBuilder: (context, index) {
                      return _VoiceRoomCard(
                        room: rooms[index],
                        service: _service,
                        onTap: () => _openRoom(rooms[index]),
                      );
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

class _VoiceRoomDraft {
  final String title;
  final String description;
  final bool isPrivate;

  const _VoiceRoomDraft({
    required this.title,
    required this.description,
    required this.isPrivate,
  });
}

class _VoiceRoomCard extends StatelessWidget {
  final VoiceRoom room;
  final VoiceRoomService service;
  final VoidCallback onTap;

  const _VoiceRoomCard({
    required this.room,
    required this.service,
    required this.onTap,
  });

  Future<void> _claimPlace(BuildContext context) async {
    final userId = AppRepository.currentUserId;

    final claimed = service.claimYourPlace(
      roomId: room.id,
      userId: userId,
      userName: AppRepository.instance.getUserName(AppRepository.currentUserId),
    );

    if (!context.mounted) return;

    if (claimed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✨ Your place in ${room.title} is now yours.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final userId = AppRepository.currentUserId;

    final people = service.participants(room.id);
    final panel = people
        .where((person) => person.role != VoiceRoomRole.listener)
        .toList();

    final membership = service.membership(room.id, userId);
    final relationshipLevel = service.relationshipLevelFor(room.id, userId);
    final relationshipLabel = service.relationshipLabelFor(room.id, userId);

    final gravity = service.voiceRoomGravityPrompt(
      roomId: room.id,
      userId: userId,
      voiceRoomName: room.title,
    );

    final shouldOfferClaim = service.shouldOfferClaimYourPlace(
      roomId: room.id,
      userId: userId,
    );

    final isMember =
        membership?.isMember == true ||
        relationshipLevel == VoiceRoomMembershipLevel.member;

    final isTeam = relationshipLevel == VoiceRoomMembershipLevel.circleTeam;

    final visits = membership?.visits ?? 0;
    final connections = service.membershipCount(room.id);

    String orbitText;

    if (isMember) {
      orbitText = connections == 1
          ? '1 person has kept this V.R close'
          : '$connections people have kept this V.R close';
    } else if (relationshipLevel == VoiceRoomMembershipLevel.regular) {
      orbitText = visits > 0
          ? 'You have found your way back $visits times'
          : 'This V.R is becoming familiar';
    } else if (relationshipLevel == VoiceRoomMembershipLevel.familiar) {
      orbitText = visits > 1
          ? 'You have returned $visits times'
          : 'You have started a connection here';
    } else if (isTeam) {
      orbitText = 'You help shape this V.R';
    } else {
      orbitText = connections > 0
          ? '$connections people in this V.R'
          : 'A place waiting for its people';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              border: Border.all(
                color: isMember
                    ? scheme.primary.withValues(alpha: .28)
                    : scheme.onSurface.withValues(alpha: .07),
              ),
              borderRadius: BorderRadius.circular(26),
              gradient: isMember
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: .07),
                        scheme.surface,
                      ],
                    )
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ------------------------------------------------
                // LIVE + RELATIONSHIP
                // ------------------------------------------------
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 8, color: Colors.red),
                          SizedBox(width: 5),
                          Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.red,
                              letterSpacing: .8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        relationshipLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface.withValues(alpha: .70),
                        ),
                      ),
                    ),
                    if (room.isPrivate)
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 17,
                        color: scheme.onSurface.withValues(alpha: .55),
                      ),
                  ],
                ),

                const SizedBox(height: 15),

                // ------------------------------------------------
                // CIRCLE IDENTITY
                // ------------------------------------------------
                Text(
                  room.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    height: 1.12,
                  ),
                ),

                if (room.description.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    room.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: .64),
                      height: 1.32,
                    ),
                  ),
                ],

                const SizedBox(height: 14),

                // ------------------------------------------------
                // ORBIT / RELATIONSHIP LANGUAGE
                // ------------------------------------------------
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: .055),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isMember
                            ? Icons.favorite_rounded
                            : Icons.public_rounded,
                        size: 17,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          orbitText,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface.withValues(alpha: .75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ------------------------------------------------
                // LIVE PEOPLE
                // ------------------------------------------------
                if (panel.isNotEmpty)
                  SizedBox(
                    height: 43,
                    child: Row(
                      children: [
                        Expanded(child: _AvatarCluster(people: panel)),
                        const SizedBox(width: 8),
                        _Stat(
                          icon: Icons.record_voice_over_rounded,
                          value: '${panel.length}',
                        ),
                        const SizedBox(width: 10),
                        _Stat(
                          icon: Icons.people_outline_rounded,
                          value: '${people.length}',
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      _Stat(
                        icon: Icons.people_outline_rounded,
                        value: '${people.length}',
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Be part of the conversation',
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurface.withValues(alpha: .58),
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 16),

                // ------------------------------------------------
                // CIRCLE GRAVITY
                // ------------------------------------------------
                if (shouldOfferClaim && gravity.eligible) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(19),
                      color: scheme.secondary.withValues(alpha: .09),
                      border: Border.all(
                        color: scheme.secondary.withValues(alpha: .16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          gravity.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                          ),
                        ),
                        if (gravity.message.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            gravity.message,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: scheme.onSurface.withValues(alpha: .67),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => _claimPlace(context),
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 17,
                          ),
                          label: const Text(
                            'CLAIM YOUR PLACE',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: .3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                ],

                // ------------------------------------------------
                // MEMBER CONTINUITY
                // ------------------------------------------------
                if (isMember)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const Text('❤️', style: TextStyle(fontSize: 20)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Your place is here',
                                style: TextStyle(fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                membership?.claimedAt != null
                                    ? 'This V.R is part of your journey.'
                                    : 'You chose to keep this V.R close.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurface.withValues(
                                    alpha: .63,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                if (isMember) const SizedBox(height: 15),

                // ------------------------------------------------
                // ONE PRIMARY ACTION
                // ------------------------------------------------
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: onTap,
                    child: Text(
                      isMember ? 'ENTER YOUR V.R' : 'ENTER V.R',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ------------------------------------------------
                // HOST
                // ------------------------------------------------
                Row(
                  children: [
                    CircleAvatar(
                      radius: 13,
                      child: Text(
                        room.hostName.isEmpty
                            ? '?'
                            : room.hostName[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${room.hostName} is hosting',
                        style: TextStyle(
                          color: scheme.onSurface.withValues(alpha: .60),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: scheme.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarCluster extends StatelessWidget {
  final List<VoiceRoomParticipant> people;

  const _AvatarCluster({required this.people});

  @override
  Widget build(BuildContext context) {
    final visible = people.take(4).toList();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var index = 0; index < visible.length; index++)
          Positioned(
            left: index * 29.0,
            child: CircleAvatar(
              radius: 21,
              backgroundColor: Theme.of(context).colorScheme.surface,
              child: CircleAvatar(
                radius: 18,
                child: Text(
                  visible[index].name.isEmpty
                      ? '?'
                      : visible[index].name[0].toUpperCase(),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value;

  const _Stat({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17),
        const SizedBox(width: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class _EmptyVoiceRooms extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyVoiceRooms({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: .10),
              ),
              child: Icon(
                Icons.graphic_eq_rounded,
                size: 44,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Start the conversation',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const Text(
              'There are no live V.Rs right now. Create one and let people drop in.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Start a V.R'),
            ),
          ],
        ),
      ),
    );
  }
}
