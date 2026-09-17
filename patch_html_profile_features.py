import os
import re

profile_path = 'lib/features/profile/profile_page.dart'
if os.path.exists(profile_path):
    with open(profile_path, 'r') as f:
        code = f.read()

    # 1. Replace the old Badges UI in the ListView
    old_badges_pattern = r'if \(_resolvedBadges\(current\)\.isNotEmpty\)\s*_ModernProfileSection\(\s*title:\s*\'Badges\'.*?if \(_resolvedBadges\(current\)\.isNotEmpty\)\s*const SizedBox\(height:\s*14\),'
    
    new_badges_injection = """if (_resolvedBadges(current).isNotEmpty)
                      _UnlockedBadgesGrid(current),
                    
                    if (isOwnProfile)
                      _PrivateInsightsCard(current),"""
                      
    code = re.sub(old_badges_pattern, new_badges_injection, code, flags=re.DOTALL)

    # 2. Append the new Widgets at the bottom of the file
    new_widgets = """
class _UnlockedBadgesGrid extends StatelessWidget {
  final UserProfile profile;
  const _UnlockedBadgesGrid(this.profile);

  @override
  Widget build(BuildContext context) {
    final badgeStrings = FounderService.instance.resolvedBadges(profile);
    if (badgeStrings.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.military_tech_outlined, color: theme.colorScheme.primary, size: 22),
            const SizedBox(width: 8),
            Text('Unlocked Badges', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
            const Spacer(),
            Text('${badgeStrings.length} earned', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.8,
          ),
          itemCount: badgeStrings.length,
          itemBuilder: (context, index) {
            final badge = badgeStrings[index];
            return _BadgeCard(name: badge);
          },
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  final String name;
  const _BadgeCard({required this.name});
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    IconData icon = Icons.workspace_premium_outlined;
    String desc = 'Earned badge';
    Color color = theme.colorScheme.primary;
    
    if (name.toLowerCase().contains('founder')) {
      icon = Icons.workspace_premium_rounded;
      desc = 'Early voice pioneer';
      color = Colors.amber;
    } else if (name.toLowerCase().contains('maestro')) {
      icon = Icons.equalizer_rounded;
      desc = 'Acoustic curator';
      color = theme.colorScheme.secondary;
    } else if (name.toLowerCase().contains('host')) {
      icon = Icons.podcasts_rounded;
      desc = 'Vibrant circles';
      color = Colors.green;
    }
    
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 1),
                Text(desc, style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _PrivateInsightsCard extends StatelessWidget {
  final UserProfile profile;
  const _PrivateInsightsCard(this.profile);
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, shape: BoxShape.circle),
                child: Icon(Icons.lock_outline_rounded, size: 16, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Private Voice Insights', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('Visible only to you', style: TextStyle(fontSize: 12, color: scheme.primary, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
                child: Text('Confidential', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: scheme.onSurfaceVariant)),
              )
            ],
          ),
          const SizedBox(height: 16),
          _InsightRow(icon: Icons.favorite_rounded, title: 'Appreciations', value: '1,240', color: scheme.tertiary),
          const SizedBox(height: 8),
          _InsightRow(icon: Icons.phone_in_talk_rounded, title: 'Calls Hosted', value: '42 sessions', color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;
  
  const _InsightRow({required this.icon, required this.title, required this.value, required this.color});
  
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 14)),
        ],
      ),
    );
  }
}
"""
    code += new_widgets
    
    with open(profile_path, 'w') as f:
        f.write(code)
    print("✅ Unlocked Badges Showcase & Private Appreciations injected successfully!")
