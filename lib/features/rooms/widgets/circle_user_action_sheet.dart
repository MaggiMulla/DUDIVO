import 'package:flutter/material.dart';

import '../../../core/models/circle_governance.dart';
import '../../../core/services/circle_governance_service.dart';

class CircleUserActionSheet extends StatelessWidget {
  final String roomId;
  final String roomName;

  final String actorId;
  final String actorName;

  final String targetUserId;
  final String targetUserName;

  final bool targetOnPanel;

  final VoidCallback? onMoveToListeners;

  const CircleUserActionSheet({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.actorId,
    required this.actorName,
    required this.targetUserId,
    required this.targetUserName,
    this.targetOnPanel = false,
    this.onMoveToListeners,
  });

  @override
  Widget build(BuildContext context) {
    final governance = CircleGovernanceService.instance;

    final authority = governance.authority(roomId: roomId, userId: actorId);

    final canSessionModerate = governance.canSessionModerate(
      roomId: roomId,
      userId: actorId,
    );

    final canPermanentModerate = governance.canManagePermanentModeration(
      roomId: roomId,
      userId: actorId,
    );

    return SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('View Profile'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: const Icon(Icons.auto_stories_outlined),
            title: const Text('Circle Story'),
            onTap: () => Navigator.pop(context),
          ),

          if (canSessionModerate && targetOnPanel)
            ListTile(
              leading: const Icon(Icons.keyboard_arrow_down),
              title: const Text('Move to Listeners'),
              onTap: () {
                onMoveToListeners?.call();
                Navigator.pop(context);
              },
            ),

          if (canPermanentModerate) ...[
            const Divider(),

            ListTile(
              leading: const Icon(Icons.volume_off_outlined),
              title: const Text('Revoke Participation'),
              onTap: () {
                Navigator.pop(context);
                _reasonDialog(
                  context,
                  title: 'REVOKE PARTICIPATION',
                  action: 'REVOKE',
                  onConfirm: (reason) {
                    governance.revoke(
                      roomId: roomId,
                      targetUserId: targetUserId,
                      targetUserName: targetUserName,
                      actorId: actorId,
                      actorName: actorName,
                      reason: reason,
                    );
                  },
                );
              },
            ),

            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Ban from Circle'),
              onTap: () {
                Navigator.pop(context);
                _reasonDialog(
                  context,
                  title: 'BAN FROM CIRCLE',
                  action: 'BAN',
                  destructive: true,
                  onConfirm: (reason) {
                    governance.ban(
                      roomId: roomId,
                      targetUserId: targetUserId,
                      targetUserName: targetUserName,
                      actorId: actorId,
                      actorName: actorName,
                      reason: reason,
                    );
                  },
                );
              },
            ),
          ],

          if (authority == CircleAuthority.owner ||
              authority == CircleAuthority.admin)
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Assign Call Mod'),
              onTap: () {
                governance.assignCallMod(
                  roomId: roomId,
                  actorId: actorId,
                  targetUserId: targetUserId,
                );
                Navigator.pop(context);
              },
            ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _reasonDialog(
    BuildContext context, {
    required String title,
    required String action,
    required ValueChanged<String> onConfirm,
    bool destructive = false,
  }) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Reason for action',
            hintText: 'Write reason...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () {
              final reason = controller.text.trim();

              if (reason.isEmpty) return;

              onConfirm(reason);
              Navigator.pop(context);
            },
            child: Text(action),
          ),
        ],
      ),
    );
  }
}
