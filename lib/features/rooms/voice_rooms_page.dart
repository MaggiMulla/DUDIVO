import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/circle_membership.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/voice_room_service.dart';
import 'voice_room_page.dart';

class VoiceRoomsPage extends StatefulWidget {
  const VoiceRoomsPage({super.key});

  @override
  State<VoiceRoomsPage> createState() => _VoiceRoomsPageState();
}

class _VoiceRoomsPageState extends State<VoiceRoomsPage> {
  final VoiceRoomService _service = VoiceRoomService.instance;

  @override
  void initState() {
    super.initState();
    _service.start();
  }

  Future<void> _openCircle(VoiceRoom room) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(
          roomId: room.id,
          title: room.title,
          subtitle: room.description,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _createCircle() async {
    final title = TextEditingController();
    final description = TextEditingController();
    var privateCircle = false;

    final draft = await showModalBottomSheet<_CircleDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final scheme = Theme.of(context).colorScheme;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              50,
              12,
              MediaQuery.viewInsetsOf(context).bottom + 12,
            ),
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(30),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 42,
                          height: 5,
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Create a Circle',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Create a place people can discover and return to.',
                          ),
                        ),
                        const SizedBox(height: 22),
                        TextField(
                          controller: title,
                          maxLength: 70,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Circle name',
                            hintText: 'What is this place about?',
                            prefixIcon: Icon(Icons.circle_outlined),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: description,
                          maxLength: 180,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                            hintText: 'Set the atmosphere.',
                            alignLabelWithHint: true,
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
                                ? 'Keep discovery limited to invited people.'
                                : 'Let people discover this place.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: FilledButton(
                            onPressed: () {
                              final value = title.text.trim();
                              if (value.isEmpty) return;
                              Navigator.of(sheetContext).pop(
                                _CircleDraft(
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
            ),
          );
        },
      ),
    );
    title.dispose();
    description.dispose();

    if (draft == null || !mounted) return;

    final room = _service.create(
      title: draft.title,
      description: draft.description,
      hostId: AppRepository.currentUserId,
      hostName: 'You',
      isPrivate: draft.isPrivate,
    );

    if (!mounted) return;
    await _openCircle(room);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rooms = _service.allRooms;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createCircle,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create Circle',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await _service.start();
            if (mounted) setState(() {});
          },
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [scheme.primary, scheme.secondary],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: .22),
                                  blurRadius: 18,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.circle,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Circles',
                                  style: TextStyle(
                                    fontSize: 29,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -.8,
                                  ),
                                ),
                                SizedBox(height: 3),
                                Text('Discover places, not temporary rooms.'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: LinearGradient(
                            colors: [
                              scheme.primary.withValues(alpha: .13),
                              scheme.secondary.withValues(alpha: .08),
                            ],
                          ),
                          border: Border.all(
                            color: scheme.primary.withValues(alpha: .12),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.explore_rounded, size: 28),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Every Circle can be alive or quiet. Enter to experience the place, return when it feels familiar, and claim your place only when you choose.',
                                style: TextStyle(height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      Text(
                        rooms.isEmpty
                            ? 'Your Circles'
                            : '${rooms.length} Circles',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'LIVE shows what is happening now. Offline Circles remain discoverable.',
                      ),
                    ],
                  ),
                ),
              ),
              if (rooms.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyCircles(),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 110),
                  sliver: SliverList.builder(
                    itemCount: rooms.length,
                    itemBuilder: (_, index) => _CircleCard(
                      room: rooms[index],
                      service: _service,
                      onTap: () => _openCircle(rooms[index]),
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

class _CircleDraft {
  final String title;
  final String description;
  final bool isPrivate;
  const _CircleDraft({
    required this.title,
    required this.description,
    required this.isPrivate,
  });
}

class _CircleCard extends StatelessWidget {
  final VoiceRoom room;
  final VoiceRoomService service;
  final VoidCallback onTap;
  const _CircleCard({
    required this.room,
    required this.service,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final userId = AppRepository.currentUserId;
    final relationship = service.relationshipLevelFor(room.id, userId);
    final live = room.status == VoiceRoomStatus.live;
    final spotlight = AppRepository.instance.isCircleSpotlighted(room.id);

    final relationshipText = switch (relationship) {
      CircleMembershipLevel.visitor => 'Visitor',
      CircleMembershipLevel.familiar => 'Familiar',
      CircleMembershipLevel.regular => 'Regular',
      CircleMembershipLevel.member => 'Member',
      CircleMembershipLevel.circleTeam => 'Circle Team',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: spotlight
                    ? scheme.primary.withValues(alpha: .30)
                    : scheme.onSurface.withValues(alpha: .08),
              ),
              gradient: spotlight
                  ? LinearGradient(
                      colors: [
                        scheme.primary.withValues(alpha: .08),
                        scheme.surface,
                      ],
                    )
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.primaryContainer,
                      ),
                      child: Icon(Icons.circle, color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        room.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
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
                          color: live
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                if (room.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 13),
                  Text(
                    room.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(height: 1.35),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    _Pill(
                      icon: Icons.auto_awesome_rounded,
                      text: relationshipText,
                    ),
                    if (spotlight && live) ...[
                      const SizedBox(width: 7),
                      _Pill(
                        icon: Icons.graphic_eq_rounded,
                        text:
                            '${room.speakerCount} panel • ${room.listenerCount} listening',
                      ),
                    ],
                    const Spacer(),
                    const Icon(Icons.arrow_forward_rounded, size: 19),
                  ],
                ),
                const SizedBox(height: 13),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: onTap,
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
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Pill({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _EmptyCircles extends StatelessWidget {
  const _EmptyCircles();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.circle_outlined,
              size: 66,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 18),
            const Text(
              'No Circles yet',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 7),
            const Text(
              'Create a place for a conversation to grow.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
