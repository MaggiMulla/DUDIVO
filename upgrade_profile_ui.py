import os
import re

profile_path = 'lib/features/profile/profile_page.dart'
if os.path.exists(profile_path):
    with open(profile_path, 'r') as f:
        code = f.read()

    # 1. Nullify the old clunky Identity Card
    old_identity_class_pattern = r'class _ModernIdentityCard extends StatelessWidget \{.*?Widget build\(BuildContext context\) \{.*?\}\n\}'
    new_identity_class = '''class _ModernIdentityCard extends StatelessWidget {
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
}'''
    code = re.sub(old_identity_class_pattern, new_identity_class, code, flags=re.DOTALL)

    # 2. Rewrite the Hero to be a beautiful Wakie-style centered cover
    old_hero_pattern = r'class _ModernProfileHero extends StatelessWidget \{.*?Widget build\(BuildContext context\) \{.*?\n\}\n\}'
    new_hero_class = '''class _ModernProfileHero extends StatelessWidget {
  final UserProfile profile;
  final bool editable;
  final String? profileImagePath;
  final VoidCallback? onProfilePictureTap;
  final Widget badge;

  const _ModernProfileHero({
    super.key,
    required this.profile,
    required this.editable,
    required this.profileImagePath,
    required this.onProfilePictureTap,
    required this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final initial = profile.displayName.trim().isEmpty ? 'D' : profile.displayName.trim().characters.first.toUpperCase();

    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              height: 130,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [scheme.primaryContainer, scheme.tertiaryContainer],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            Positioned(
              bottom: -50,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
                    child: Material(
                      color: scheme.surfaceContainerHighest,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onProfilePictureTap,
                        child: SizedBox(
                          width: 104,
                          height: 104,
                          child: profileImagePath != null && profileImagePath!.trim().isNotEmpty
                              ? Image.file(File(profileImagePath!), fit: BoxFit.cover, errorBuilder: (_, _, _) => _InitialAvatar(name: initial))
                              : _InitialAvatar(name: initial),
                        ),
                      ),
                    ),
                  ),
                  Positioned(bottom: 2, right: 2, child: badge),
                  if (profile.isOnline)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(color: Colors.green, shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 3)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 60),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                profile.displayName,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (profile.age != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12)
                ),
                child: Text(
                  '${profile.age}', 
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: scheme.primary)
                ),
              ),
            ]
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'ID: ${profile.profileCode}',
          style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildStatItem('Echoes', '${profile.echoCount}', theme),
            Container(width: 1, height: 24, color: scheme.outlineVariant.withValues(alpha: 0.5)),
            _buildStatItem('Voice', profile.availableForCalls ? 'Open' : 'Muted', theme),
            Container(width: 1, height: 24, color: scheme.outlineVariant.withValues(alpha: 0.5)),
            _buildStatItem('Status', profile.isOnline ? 'Online' : 'Away', theme),
          ],
        ),
      ],
    );
  }
  
  Widget _buildStatItem(String label, String value, ThemeData theme) {
    return Column(
      children: [
        Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, fontWeight: FontWeight.w700)),
      ],
    );
  }
}'''
    code = re.sub(old_hero_pattern, new_hero_class, code, flags=re.DOTALL)

    # 3. Clean up the spacing where the IdentityCard used to be
    code = code.replace("const SizedBox(height: 20),\n\n                    _ModernIdentityCard", "_ModernIdentityCard")
    code = code.replace("                    const SizedBox(height: 14),\n\n                    if ((current.bio ?? '').trim().isNotEmpty)", "                    if ((current.bio ?? '').trim().isNotEmpty)")

    # 4. Replace the old labels and inject LIVE DATA numbers!
    old_act_block = """                      child: Row(
                        children: [
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.forum_outlined,
                              label: 'Topics',
                              value: '—',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.graphic_eq_rounded,
                              label: 'Clubs',
                              value: '—',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.favorite_border_rounded,
                              label: 'Favorites',
                              value: '—',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.person_add_alt_1_outlined,
                              label: 'Faved you',
                              value: '—',
                            ),
                          ),
                        ],
                      ),"""
    
    new_act_block = """                      child: Row(
                        children: [
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.forum_outlined,
                              label: 'Posts',
                              value: '${AppRepository.instance.communityTopics.where((t) => t.creatorId == current.id).length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.graphic_eq_rounded,
                              label: 'Circles',
                              value: '${AppRepository.instance.communityTopics.where((t) => t.isCircle && t.creatorId == current.id).length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.favorite_border_rounded,
                              label: 'Favorites',
                              value: '${AppRepository.instance.favoriteTopics.length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.person_add_alt_1_outlined,
                              label: 'Echoes',
                              value: '${current.echoCount}',
                            ),
                          ),
                        ],
                      ),"""
    code = code.replace(old_act_block, new_act_block)

    with open(profile_path, 'w') as f:
        f.write(code)
    print("✅ Profile Page transformed successfully!")
