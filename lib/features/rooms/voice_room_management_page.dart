import 'package:flutter/material.dart';

import '../../core/models/voice_room_governance.dart';
import '../../core/services/voice_room_governance_service.dart';
import '../../core/models/voice_room_moderation.dart';

class VoiceRoomManagementPage extends StatefulWidget {
  final String roomId;
  final String roomName;

  final String actorId;
  final String actorName;

  const VoiceRoomManagementPage({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.actorId,
    required this.actorName,
  });

  @override
  State<VoiceRoomManagementPage> createState() =>
      _VoiceRoomManagementPageState();
}

class _VoiceRoomManagementPageState extends State<VoiceRoomManagementPage> {
  final governance = VoiceRoomGovernanceService.instance;

  bool get canManage => governance.canManagePermanentModeration(
    roomId: widget.roomId,
    userId: widget.actorId,
  );

  bool get isOwner =>
      governance.isOwner(roomId: widget.roomId, userId: widget.actorId);

  @override
  Widget build(BuildContext context) {
    if (!canManage) {
      return Scaffold(
        appBar: AppBar(title: const Text('V.R MANAGEMENT')),
        body: const Center(
          child: Text('You do not have access to V.R Management.'),
        ),
      );
    }

    final revoked = governance.revokedUsers(widget.roomId);

    final banned = governance.bannedUsers(widget.roomId);

    final appeals = governance.appeals(roomId: widget.roomId);

    final logs = governance.moderationLogs(roomId: widget.roomId);

    return Scaffold(
      appBar: AppBar(title: const Text('V.R MANAGEMENT')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.roomName,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 24),

          _title(context, 'REVOKED'),
          ...revoked.map(
            (profile) => _moderationTile(context, profile, revoked: true),
          ),
          if (revoked.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No revoked users.'),
            ),

          const SizedBox(height: 24),
          _title(context, 'BANNED'),
          ...banned.map(
            (profile) => _moderationTile(context, profile, banned: true),
          ),
          if (banned.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No banned users.'),
            ),

          const SizedBox(height: 24),
          _title(context, 'APPEALS'),

          ...appeals.map(
            (appeal) => Card(
              child: ListTile(
                title: Text(appeal.userName),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appeal.explanation),
                    const SizedBox(height: 4),
                    Text('Status: ${appeal.status.name.toUpperCase()}'),
                  ],
                ),
                trailing: appeal.status == VoiceRoomAppealStatus.pending
                    ? PopupMenuButton<VoiceRoomAppealStatus>(
                        onSelected: (status) {
                          governance.reviewAppeal(
                            roomId: widget.roomId,
                            appealId: appeal.id,
                            actorId: widget.actorId,
                            actorName: widget.actorName,
                            status: status,
                          );

                          setState(() {});
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: VoiceRoomAppealStatus.reviewed,
                            child: Text('Mark reviewed'),
                          ),
                          PopupMenuItem(
                            value: VoiceRoomAppealStatus.accepted,
                            child: Text('Accept'),
                          ),
                          PopupMenuItem(
                            value: VoiceRoomAppealStatus.rejected,
                            child: Text('Reject'),
                          ),
                        ],
                      )
                    : null,
              ),
            ),
          ),

          if (appeals.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No appeals.'),
            ),

          const SizedBox(height: 24),
          _title(context, 'MODERATION LOGS'),

          ...logs.map(
            (record) => Card(
              child: ListTile(
                title: Text(
                  '${(record.userName)} · ${record.action.name.toUpperCase()}',
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text('Reason: ${(record.reason)}'),
                    Text(
                      'By: ${(record.performedByName)} · '
                      '${record.performedByAuthority.name}',
                    ),
                    Text('Time: ${_date(record.createdAt)}'),
                  ],
                ),
                trailing: isOwner
                    ? IconButton(
                        tooltip: 'Delete log',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          governance.deleteModerationLog(
                            roomId: widget.roomId,
                            actorId: widget.actorId,
                            recordId: record.id,
                          );
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),

          if (logs.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No active moderation logs.'),
            ),
        ],
      ),
    );
  }

  Widget _title(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900),
    );
  }

  Widget _moderationTile(
    BuildContext context,
    VoiceRoomModerationProfile profile, {
    bool revoked = false,
    bool banned = false,
  }) {
    final label = revoked ? 'REVOKED' : 'BANNED';

    return Card(
      child: ListTile(
        title: Text(profile.userId),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            if ((profile.reason ?? '').isNotEmpty)
              Text('Reason: ${profile.reason}'),
            if ((profile.moderatedByName ?? '').isNotEmpty)
              Text('By: ${profile.moderatedByName}'),
          ],
        ),
        trailing: TextButton(
          onPressed: () {
            if (revoked) {
              governance.unrevoke(
                roomId: widget.roomId,
                targetUserId: profile.userId,
                targetUserName: profile.userId,
                actorId: widget.actorId,
                actorName: widget.actorName,
              );
            }

            if (banned) {
              governance.unban(
                roomId: widget.roomId,
                targetUserId: profile.userId,
                targetUserName: profile.userId,
                actorId: widget.actorId,
                actorName: widget.actorName,
              );
            }

            setState(() {});
          },
          child: Text(revoked ? 'UNREVOKE' : 'UNBAN'),
        ),
      ),
    );
  }

  String _date(DateTime value) {
    final local = value.toLocal();

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${months[local.month - 1]} ${local.day}, ${local.year} • '
        '$hour:$minute $period';
  }
}
