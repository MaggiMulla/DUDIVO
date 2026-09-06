import 'package:flutter/material.dart';

/// Compact reusable Founder identity badge.
///
/// This is presentation-only and does not imply moderation authority.
class FounderBadge extends StatelessWidget {
  final bool compact;

  const FounderBadge({
    super.key,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (compact) {
      return Tooltip(
        message: 'DUDIVO Founder',
        child: Icon(
          Icons.workspace_premium_rounded,
          size: 18,
          color: theme.colorScheme.primary,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            size: 16,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 5),
          Text(
            'Founder',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
