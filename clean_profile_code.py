import os

profile_path = 'lib/features/profile/profile_page.dart'
if os.path.exists(profile_path):
    with open(profile_path, 'r') as f:
        code = f.read()

    # 1. Remove the leftover widget call
    code = code.replace("""_ModernIdentityCard(
                      profile: current,
                      isOnline: current.isOnline,
                      availableForCalls: current.availableForCalls,
                    ),""", "")

    # 2. Define the exact obsolete classes
    identity_card_code = """class _ModernIdentityCard extends StatelessWidget {
  final UserProfile profile;
  final bool isOnline;
  final bool availableForCalls;

  const _ModernIdentityCard({
    super.key,
    required this.profile,
    required this.isOnline,
    required this.availableForCalls,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}"""

    metric_code = """class _IdentityMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _IdentityMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Icon(icon, size: 19, color: theme.colorScheme.primary),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}"""

    divider_code = """class _VerticalDivider extends StatelessWidget {
  const _VerticalDivider();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 42,
      color: Theme.of(context).colorScheme.outlineVariant,
    );
  }
}"""

    # 3. Strip them out completely
    code = code.replace(identity_card_code, "")
    code = code.replace(metric_code, "")
    code = code.replace(divider_code, "")

    with open(profile_path, 'w') as f:
        f.write(code)
    
    print("✅ Dead code successfully removed from profile_page.dart!")
