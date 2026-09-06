import 'package:flutter/material.dart';

import '../../../core/models/user_profile.dart';
import '../../../core/services/founder_identity_service.dart';
import 'founder_badge.dart';

/// Founder profile identity presentation.
///
/// This section only renders when the viewed profile is a Founder.
class FounderIdentitySection extends StatelessWidget {
  final UserProfile profile;

  const FounderIdentitySection({
    super.key,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final identity = FounderIdentityService.instance.resolve(profile);

    if (!identity.isFounder) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FounderBadge(),
          const SizedBox(height: 12),
          Text(
            identity.title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            identity.description,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
