import 'package:flutter/material.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/services/founder_permission_service.dart';

/// Foundation UI for future Founder-only product tools.
///
/// Actions are intentionally non-destructive placeholders until dedicated
/// backend authorization and audit flows are connected.
class FounderToolsSection extends StatelessWidget {
  final UserProfile profile;

  const FounderToolsSection({
    super.key,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final permissions = FounderPermissionService.instance;

    if (!permissions.canUseProductTools(profile)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Text(
                  'Founder tools',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Product-level tools are available only through explicitly '
              'authorized Founder workflows. Safety and moderation rules '
              'remain unchanged.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            const _FounderBoundaryRow(
              icon: Icons.verified_user_outlined,
              text: 'Identity and product access foundation active',
            ),
            const _FounderBoundaryRow(
              icon: Icons.shield_outlined,
              text: 'Safety restrictions cannot be bypassed',
            ),
            const _FounderBoundaryRow(
              icon: Icons.people_outline,
              text: 'Circle moderation still follows session authority',
            ),
          ],
        ),
      ),
    );
  }
}

class _FounderBoundaryRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FounderBoundaryRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
