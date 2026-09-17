import 'package:flutter/material.dart';

import '../../../core/services/premium_state_service.dart';
import '../../../core/utils/premium_appearance.dart';

/// Reusable Premium appearance settings.
///
/// This widget intentionally operates through [PremiumStateService] so
/// profile pages do not need to know Premium persistence internals.
class PremiumProfileSettingsSection extends StatefulWidget {
  final String userId;
  final VoidCallback? onChanged;

  const PremiumProfileSettingsSection({
    super.key,
    required this.userId,
    this.onChanged,
  });

  @override
  State<PremiumProfileSettingsSection> createState() =>
      _PremiumProfileSettingsSectionState();
}

class _PremiumProfileSettingsSectionState
    extends State<PremiumProfileSettingsSection> {
  final PremiumStateService _premium = PremiumStateService.instance;

  void _refresh() {
    if (!mounted) return;
    setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _premium.profileFor(widget.userId);

    if (!profile.isPremium) {
      return const SizedBox.shrink();
    }

    final avatarShape = _premium.avatarShapeFor(widget.userId);
    final badgeStyle = _premium.badgeStyleFor(widget.userId);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Premium profile',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Customize how your DUDIVO profile appears.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            DropdownButtonFormField<PremiumAvatarShape>(
              initialValue: avatarShape,
              decoration: const InputDecoration(
                labelText: 'Avatar shape',
                border: OutlineInputBorder(),
              ),
              items: PremiumAvatarShape.values
                  .map(
                    (shape) => DropdownMenuItem<PremiumAvatarShape>(
                      value: shape,
                      child: Text(
                        PremiumAppearance.labelForAvatarShape(shape),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (shape) {
                if (shape == null) return;

                _premium.updateAvatarShape(
                  userId: widget.userId,
                  shape: shape,
                );

                _refresh();
              },
            ),

            const SizedBox(height: 16),

            DropdownButtonFormField<PremiumBadgeStyle>(
              initialValue: badgeStyle,
              decoration: const InputDecoration(
                labelText: 'Badge style',
                border: OutlineInputBorder(),
              ),
              items: PremiumBadgeStyle.values
                  .where(
                    (style) =>
                        style != PremiumBadgeStyle.none &&
                        style != PremiumBadgeStyle.founder,
                  )
                  .map(
                    (style) => DropdownMenuItem<PremiumBadgeStyle>(
                      value: style,
                      child: Row(
                        children: <Widget>[
                          Icon(
                            PremiumAppearance.badgeIcon(style),
                            size: 18,
                            color: PremiumAppearance.badgeColor(style),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            PremiumAppearance.labelForBadge(style),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (style) {
                if (style == null) return;

                _premium.updateBadgeStyle(
                  userId: widget.userId,
                  style: style,
                );

                _refresh();
              },
            ),

            const SizedBox(height: 16),

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Profile visitor history'),
              subtitle: const Text(
                'Allow Premium visitor history access on your profile.',
              ),
              value: profile.showProfileVisitors,
              onChanged: (enabled) {
                _premium.setVisitorAccess(
                  userId: widget.userId,
                  enabled: enabled,
                );

                _refresh();
              },
            ),

            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Circle protection'),
              subtitle: const Text(
                'Enable Premium protection controls for your Circles.',
              ),
              value: profile.circlePasswordProtection,
              onChanged: (enabled) {
                _premium.setCircleProtection(
                  userId: widget.userId,
                  enabled: enabled,
                );

                _refresh();
              },
            ),
          ],
        ),
      ),
    );
  }
}
