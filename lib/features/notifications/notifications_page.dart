import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/models/pulse_item.dart';
import '../../core/services/pulse_service.dart';
import '../profile/profile_page.dart';
import '../rooms/voice_room_page.dart';

/// Unified DUDIVO activity center.
///
/// Pulse combines Voice Room activity, social activity, achievements,
/// notifications, and important system events into one live feed.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final PulseService _pulse = PulseService.instance;

  StreamSubscription<List<PulseItem>>? _subscription;

  List<PulseItem> _items = const <PulseItem>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    _items = _pulse.items;
    _loading = false;

    _subscription = _pulse.stream.listen((items) {
      if (!mounted) return;

      setState(() {
        _items = items;
        _loading = false;
      });
    });

    unawaited(_start());
  }

  Future<void> _start() async {
    await _pulse.start();

    if (!mounted) return;

    setState(() {
      _items = _pulse.items;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _openItem(PulseItem item) async {
    if (!item.read) {
      unawaited(_pulse.markRead(item.id));
    }

    final roomId = item.roomId?.trim();
    final targetId = item.targetId?.trim();
    final actorId = item.actorId?.trim();

    // Explicit room/circle routing always has priority.
    if (item.hasRoomDestination && roomId != null && roomId.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceRoomPage(
            title: item.data['roomTitle']?.toString().trim().isNotEmpty == true
                ? item.data['roomTitle'].toString()
                : item.data['circleTitle']?.toString().trim().isNotEmpty == true
                ? item.data['circleTitle'].toString()
                : 'V.R',
            roomId: roomId,
          ),
        ),
      );
      return;
    }

    // Some activity events intentionally target a profile different from
    // the actor, such as gifts, visitor activity, and recognition.
    final profileId =
        item.destination == 'profile' && targetId != null && targetId.isNotEmpty
        ? targetId
        : actorId;

    if (profileId != null && profileId.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              ProfilePage(editable: false, profileUserId: profileId),
        ),
      );
    }
  }

  Future<void> _markAllRead() async {
    await _pulse.markAllRead();

    if (!mounted) return;

    setState(() {
      _items = _pulse.items;
    });
  }

  Future<void> _clearAll() async {
    if (_items.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear Pulse?'),
          content: const Text(
            'This will remove all activity from your Pulse feed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Clear'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _pulse.clear();
  }

  Future<void> _deleteItem(PulseItem item) async {
    await _pulse.remove(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unreadCount = _items.where((item) => !item.read).length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Pulse', style: TextStyle(fontWeight: FontWeight.w900)),
            if (_items.isNotEmpty)
              Text(
                unreadCount > 0
                    ? '$unreadCount unread'
                    : '${_items.length} updates',
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurface.withValues(alpha: .55),
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        actions: [
          if (unreadCount > 0)
            IconButton(
              tooltip: 'Mark all as read',
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded),
            ),
          if (_items.isNotEmpty)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'clear') {
                  unawaited(_clearAll());
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'clear', child: Text('Clear Pulse')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? const _PulseEmptyState()
          : RefreshIndicator(
              onRefresh: _start,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = _items[index];

                  return Dismissible(
                    key: ValueKey<String>(item.id),
                    direction: DismissDirection.endToStart,
                    background: const _DeleteBackground(),
                    onDismissed: (_) {
                      unawaited(_deleteItem(item));
                    },
                    child: _PulseCard(
                      item: item,
                      onTap: () {
                        unawaited(_openItem(item));
                      },
                      onMarkRead: item.read
                          ? null
                          : () {
                              unawaited(_pulse.markRead(item.id));
                            },
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _PulseCard extends StatelessWidget {
  final PulseItem item;
  final VoidCallback onTap;
  final VoidCallback? onMarkRead;

  const _PulseCard({
    required this.item,
    required this.onTap,
    required this.onMarkRead,
  });

  bool get _isGift =>
      item.data['action']?.toString().trim().toLowerCase() == 'gift';

  String? get _giftEmoji {
    final value = item.data['giftEmoji']?.toString().trim();

    if (value == null || value.isEmpty) {
      return null;
    }

    return value;
  }

  String? get _giftName {
    final value = item.data['giftName']?.toString().trim();

    if (value == null || value.isEmpty) {
      return null;
    }

    return value;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = _pulseStyle(item.type);

    return Material(
      color: item.read
          ? scheme.surface
          : scheme.primaryContainer.withValues(alpha: .38),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: item.read
                  ? scheme.outline.withValues(alpha: .08)
                  : style.color.withValues(alpha: .25),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: style.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: _isGift && _giftEmoji != null
                    ? Center(
                        child: Text(
                          _giftEmoji!,
                          style: const TextStyle(fontSize: 24),
                        ),
                      )
                    : Icon(style.icon, color: style.color),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: item.read
                                  ? FontWeight.w700
                                  : FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (!item.read)
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: style.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface.withValues(alpha: .66),
                        height: 1.35,
                      ),
                    ),
                    if (_isGift && _giftName != null) ...[
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: style.color.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_giftEmoji != null) ...[
                              Text(
                                _giftEmoji!,
                                style: const TextStyle(fontSize: 15),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              _giftName!,
                              style: TextStyle(
                                color: style.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: scheme.onSurface.withValues(alpha: .42),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _relativeTime(item.createdAt),
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onSurface.withValues(alpha: .48),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (item.action.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          _PulseActionChip(action: item.action),
                        ],
                        if (item.roomId != null) ...[
                          const SizedBox(width: 12),
                          Icon(
                            Icons.graphic_eq_rounded,
                            size: 14,
                            color: scheme.onSurface.withValues(alpha: .42),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'V.R',
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurface.withValues(alpha: .48),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (onMarkRead != null)
                IconButton(
                  tooltip: 'Mark as read',
                  visualDensity: VisualDensity.compact,
                  onPressed: onMarkRead,
                  icon: const Icon(Icons.done_rounded, size: 19),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PulseActionChip extends StatelessWidget {
  final String action;

  const _PulseActionChip({required this.action});

  @override
  Widget build(BuildContext context) {
    final label = switch (action) {
      'gift' => 'Gift',
      'visit' => 'Visit',
      'badge' => 'Badge',
      'achievement' => 'Achievement',
      'mention' => 'Mention',
      'compliment' => 'Compliment',
      'friend_request' => 'Friend',
      'echo_request' => 'Fav Of',
      'circle_invite' => 'V.R',
      _ => action.replaceAll('_', ' '),
    };

    return Text(
      label,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

class _PulseEmptyState extends StatelessWidget {
  const _PulseEmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: .55),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.bolt_rounded, size: 42, color: scheme.primary),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your Pulse is quiet',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'V.R moments, social activity, achievements and important updates will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurface.withValues(alpha: .58),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: .85),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
    );
  }
}

class _PulseVisualStyle {
  final IconData icon;
  final Color color;

  const _PulseVisualStyle({required this.icon, required this.color});
}

_PulseVisualStyle _pulseStyle(PulseType type) {
  switch (type) {
    case PulseType.activity:
      return const _PulseVisualStyle(
        icon: Icons.auto_awesome_rounded,
        color: Colors.blue,
      );
    case PulseType.notification:
      return const _PulseVisualStyle(
        icon: Icons.notifications_active_rounded,
        color: Colors.orange,
      );
    case PulseType.circle:
      return const _PulseVisualStyle(
        icon: Icons.graphic_eq_rounded,
        color: Colors.deepPurple,
      );
    case PulseType.social:
      return const _PulseVisualStyle(
        icon: Icons.people_alt_rounded,
        color: Colors.teal,
      );
    case PulseType.achievement:
      return const _PulseVisualStyle(
        icon: Icons.workspace_premium_rounded,
        color: Colors.amber,
      );
    case PulseType.system:
      return const _PulseVisualStyle(
        icon: Icons.info_outline_rounded,
        color: Colors.blueGrey,
      );
  }
}

String _relativeTime(DateTime dateTime) {
  final difference = DateTime.now().difference(dateTime);

  if (difference.isNegative || difference.inSeconds < 30) {
    return 'Just now';
  }

  if (difference.inMinutes < 1) {
    return '${difference.inSeconds}s ago';
  }

  if (difference.inHours < 1) {
    final minutes = difference.inMinutes;
    return '${minutes}m ago';
  }

  if (difference.inDays < 1) {
    return '${difference.inHours}h ago';
  }

  if (difference.inDays == 1) {
    return 'Yesterday';
  }

  if (difference.inDays < 7) {
    return '${difference.inDays}d ago';
  }

  final day = dateTime.day.toString().padLeft(2, '0');
  final month = dateTime.month.toString().padLeft(2, '0');

  return '$day/$month';
}
