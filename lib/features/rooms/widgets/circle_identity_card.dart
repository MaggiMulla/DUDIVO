import 'package:flutter/material.dart';

import '../../../core/models/circle_membership.dart';
import '../../../core/models/circle_governance.dart';

class CircleIdentityCard extends StatelessWidget {
  final String name;
  final CircleMembership? membership;
  final CircleAuthority authority;

  final bool showClaimedDate;
  final bool viewerIsOwner;

  final VoidCallback? onTap;

  const CircleIdentityCard({
    super.key,
    required this.name,
    required this.membership,
    this.authority = CircleAuthority.normal,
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
    if (authority == CircleAuthority.owner ||
        authority == CircleAuthority.admin) {
      return '🛡️ Circle Team';
    }

    if (authority == CircleAuthority.callMod) {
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
    if (authority == CircleAuthority.admin) {
      return scheme.error;
    }

    if (authority == CircleAuthority.callMod) {
      return Colors.deepPurple;
    }

    if (authority == CircleAuthority.owner) {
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
