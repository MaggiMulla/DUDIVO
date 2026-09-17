import os
import re

profile_path = "lib/features/profile/profile_page.dart"
if os.path.exists(profile_path):
    with open(profile_path, "r") as f:
        code = f.read()

    # Ensure clipboard services are imported
    if "import 'package:flutter/services.dart';" not in code:
        code = code.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';")

    # The pristine, fully patched widget
    clean_widget = """class _ModernProfileHero extends StatelessWidget {
  final UserProfile profile;
  final bool editable;
  final String? profileImagePath;
  final VoidCallback? onProfilePictureTap;
  final Widget badge;

  const _ModernProfileHero({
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

    final initial = profile.displayName.trim().isEmpty
        ? 'D'
        : profile.displayName.trim().characters.first.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surfaceContainerHighest.withValues(alpha: .72),
            scheme.primaryContainer.withValues(alpha: .28),
          ],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(32),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile code copied: ${profile.profileCode}')));
                  },
                  child: SizedBox(
                    width: 112,
                    height: 112,
                    child:
                        profileImagePath != null &&
                            profileImagePath!.trim().isNotEmpty
                        ? Image.file(
                            File(profileImagePath!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _InitialAvatar(name: initial),
                          )
                        : _InitialAvatar(name: initial),
                  ),
                ),
              ),
              Positioned(bottom: -9, right: -7, child: badge),
              Positioned(
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    profile.profileCode,
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (profile.isOnline)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  editable ? 'Your voice, your space.' : 'DUDIVO profile',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      profile.availableForCalls
                          ? Icons.graphic_eq_rounded
                          : Icons.graphic_eq_outlined,
                      size: 17,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        profile.availableForCalls
                            ? 'Open to conversations'
                            : 'Not taking conversations',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernEditorHero"""

    # Replace the corrupted class block
    code = re.sub(r"class _ModernProfileHero extends StatelessWidget \{.*?class _ModernEditorHero", clean_widget, code, flags=re.DOTALL)

    with open(profile_path, "w") as f:
        f.write(code)
    print("✅ Successfully rescued profile_page.dart from syntax corruption!")

