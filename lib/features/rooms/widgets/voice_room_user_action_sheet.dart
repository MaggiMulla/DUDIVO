import 'package:flutter/material.dart';

import '../../../core/models/voice_room_governance.dart';
import '../../../core/services/voice_room_governance_service.dart';
import '../../../core/services/safety_service.dart';

class VoiceRoomUserActionSheet extends StatelessWidget {
  final String roomId;
  final String roomName;

  final String actorId;
  final String actorName;

  final String targetUserId;
  final String targetUserName;

  final bool targetOnPanel;

  final VoidCallback? onMoveToListeners;

  const VoiceRoomUserActionSheet({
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
    final governance = VoiceRoomGovernanceService.instance;
    final safety = SafetyService.instance;

    final authority = governance.authority(roomId: roomId, userId: actorId);

    final canSessionModerate = governance.canSessionModerate(
      roomId: roomId,
      userId: actorId,
    );

    final canPermanentModerate = governance.canManagePermanentModeration(
      roomId: roomId,
      userId: actorId,
    );

    final blocked = safety.isBlocked(actorId, targetUserId);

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
            title: const Text('V.R Story'),
            onTap: () => Navigator.pop(context),
          ),
          const Divider(),

          ListTile(
            leading: Icon(
              blocked ? Icons.person_add_alt_1_outlined : Icons.block_outlined,
            ),
            title: Text(blocked ? 'Unblock User' : 'Block User'),
            onTap: () {
              if (blocked) {
                safety.unblock(actorId, targetUserId);
              } else {
                safety.block(actorId, targetUserId);
              }

              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    blocked
                        ? '$targetUserName has been unblocked.'
                        : '$targetUserName has been blocked.',
                  ),
                ),
              );
            },
          ),

          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Report User'),
            onTap: () {
              Navigator.pop(context);

              _reportDialog(context, safety: safety);
            },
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
              title: const Text('Ban from V.R'),
              onTap: () {
                Navigator.pop(context);
                _reasonDialog(
                  context,
                  title: 'BAN FROM V.R',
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

          if (authority == VoiceRoomAuthority.owner ||
              authority == VoiceRoomAuthority.admin)
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: const Text('Assign Call Mod'),
              onTap: () {
                final assigned = governance.assignCallMod(
                  roomId: roomId,
                  actorId: actorId,
                  targetUserId: targetUserId,
                );
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      assigned
                          ? 'Call Mod assigned.'
                          : 'Unable to assign Call Mod.',
                    ),
                  ),
                );
              },
            ),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _reportDialog(BuildContext context, {required SafetyService safety}) {
    String selectedReason = SafetyService.reportReasons.first;
    final detailsController = TextEditingController();
    var submitting = false;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (builderContext, setState) {
          return AlertDialog(
            title: Text('REPORT $targetUserName'.toUpperCase()),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: const InputDecoration(labelText: 'Reason'),
                    items: SafetyService.reportReasons
                        .map(
                          (reason) => DropdownMenuItem<String>(
                            value: reason,
                            child: Text(_reasonLabel(reason)),
                          ),
                        )
                        .toList(),
                    onChanged: submitting
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                selectedReason = value;
                              });
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: detailsController,
                    enabled: !submitting,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Details (optional)',
                      hintText: 'Tell us what happened...',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('CANCEL'),
              ),
              FilledButton(
                onPressed: submitting
                    ? null
                    : () async {
                        setState(() {
                          submitting = true;
                        });

                        try {
                          await safety.reportVoiceRoomUser(
                            userId: actorId,
                            reportedUserId: targetUserId,
                            reason: selectedReason,
                            roomId: roomId,
                            roomName: roomName,
                            details: detailsController.text,
                          );

                          if (!builderContext.mounted) {
                            return;
                          }

                          Navigator.pop(builderContext);

                          if (!context.mounted) {
                            return;
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Report submitted. Thank you for helping keep DUDIVO safe.',
                              ),
                            ),
                          );
                        } catch (error) {
                          if (!builderContext.mounted) {
                            return;
                          }

                          setState(() {
                            submitting = false;
                          });

                          ScaffoldMessenger.of(builderContext).showSnackBar(
                            SnackBar(
                              content: Text(
                                error.toString().replaceFirst(
                                  'Exception: ',
                                  '',
                                ),
                              ),
                            ),
                          );
                        }
                      },
                child: submitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('SUBMIT REPORT'),
              ),
            ],
          );
        },
      ),
    );
  }

  static String _reasonLabel(String reason) {
    return reason
        .split('_')
        .map(
          (part) => part.isEmpty
              ? part
              : '${part[0].toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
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

              if (reason.isEmpty) {
                return;
              }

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
