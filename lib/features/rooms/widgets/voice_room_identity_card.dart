import 'package:flutter/material.dart';

import '../../../core/models/voice_room_membership.dart';
import '../../../core/models/voice_room_governance.dart';

class VoiceRoomIdentityCard extends StatelessWidget {
  final String name;
  final VoiceRoomMembership? membership;
  final VoiceRoomAuthority authority;

  final bool showClaimedDate;
  final bool viewerIsOwner;

  final VoidCallback? onTap;

  const VoiceRoomIdentityCard({
    super.key,
    required this.name,
    required this.membership,
    this.authority = VoiceRoomAuthority.normal,
    this.showClaimedDate = true,
    this.viewerIsOwner = false,
    this.onTap,
  });

  String _date(DateTime value) {
    final dd = value.day.toString().padLeft(2, '0');
    final mm = value.month.toString().padLeft(2, '0');
    final yy = (value.year % 100).toString().padLeft(2, '0');

    return '$dd/$mm/$yy';
  }

  String get _identity {
    if (authority == VoiceRoomAuthority.owner ||
        authority == VoiceRoomAuthority.admin) {
      return '🛡️ V.R Team';
    }

    if (authority == VoiceRoomAuthority.callMod) {
      return '🛡️ Call Mod';
    }

    if (membership == null) {
      return '👀 Visitor';
    }

    if (membership!.isMember) {
      return '❤️ Member';
    }

    if (membership!.isRegular) {
      return '🪐 Regular';
    }

    if (membership!.isFamiliar) {
      return '🫧 Familiar';
    }

    return '👀 Visitor';
  }

  Color _identityColor(ColorScheme scheme) {
    if (authority == VoiceRoomAuthority.admin) {
      return scheme.error;
    }

    if (authority == VoiceRoomAuthority.callMod) {
      return Colors.deepPurple;
    }

    if (authority == VoiceRoomAuthority.owner) {
      return scheme.primary;
    }

    return scheme.onSurfaceVariant;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final canShowClaimedDate =
        membership?.claimedAt != null && (showClaimedDate || viewerIsOwner);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 145,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: .45),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 24,
              child: Text(
                name.isEmpty ? '?' : name[0].toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              _identity,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _identityColor(scheme),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (canShowClaimedDate) ...[
              const SizedBox(height: 3),
              Text(
                'Place claimed · ${_date(membership!.claimedAt!)}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
