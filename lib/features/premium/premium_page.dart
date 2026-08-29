import 'package:flutter/material.dart';

import '../../core/services/premium_service.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  final premium = PremiumService.instance;

  static const colors = <Color>[
    Color(0xFF6750A4),
    Color(0xFF006874),
    Color(0xFF006E1C),
    Color(0xFF9C4146),
    Color(0xFF7A4E00),
    Color(0xFF345995),
    Color(0xFF8E4585),
    Color(0xFF008577),
  ];

  static const dmColors = <Color>[
    Color(0xFF6750A4),
    Color(0xFF3F51B5),
    Color(0xFF00897B),
    Color(0xFFEF6C00),
    Color(0xFFC2185B),
    Color(0xFF546E7A),
  ];

  @override
  Widget build(BuildContext context) {
    final profile = premium.profile;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('DUDIVO Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [scheme.primary, scheme.secondary],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 34),
                SizedBox(height: 18),
                Text(
                  'Your DUDIVO space',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Make your identity, conversations and Circles feel more like you.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _section(
            context,
            title: 'Identity',
            icon: Icons.badge_rounded,
            children: [
              _feature(
                context,
                icon: Icons.color_lens_rounded,
                title: 'Name colour',
                subtitle: profile.canChangeNameColor
                    ? 'Change once every 24 hours'
                    : 'Available again after 24 hours',
                trailing: Wrap(
                  spacing: 7,
                  children: colors.map((color) {
                    return GestureDetector(
                      onTap: () {
                        premium.changeNameColor(color);
                        setState(() {});
                      },
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: color,
                        child: profile.nameColor == color
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 16,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ),
              _feature(
                context,
                icon: Icons.crop_rounded,
                title: 'Avatar shape',
                subtitle: 'Choose your signature shape',
                trailing: DropdownButton<String>(
                  value: profile.avatarShape,
                  items: const [
                    DropdownMenuItem(value: 'circle', child: Text('Circle')),
                    DropdownMenuItem(
                      value: 'squircle',
                      child: Text('Squircle'),
                    ),
                    DropdownMenuItem(value: 'diamond', child: Text('Diamond')),
                    DropdownMenuItem(value: 'hex', child: Text('Hex')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    premium.setAvatarShape(value);
                    setState(() {});
                  },
                ),
              ),
              _feature(
                context,
                icon: Icons.auto_awesome_rounded,
                title: 'Identity badge style',
                subtitle: 'A visual identity marker shown around DUDIVO',
                trailing: DropdownButton<String>(
                  value: profile.badgeStyle,
                  items: const [
                    DropdownMenuItem(value: 'orbit', child: Text('Orbit')),
                    DropdownMenuItem(value: 'halo', child: Text('Halo')),
                    DropdownMenuItem(value: 'spark', child: Text('Spark')),
                    DropdownMenuItem(value: 'pulse', child: Text('Pulse')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    premium.setBadgeStyle(value);
                    setState(() {});
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _section(
            context,
            title: 'Private conversations',
            icon: Icons.chat_rounded,
            children: [
              _feature(
                context,
                icon: Icons.palette_rounded,
                title: 'DM chat colour',
                subtitle: 'Applies only to your DMs',
                trailing: Wrap(
                  spacing: 7,
                  children: dmColors.map((color) {
                    return GestureDetector(
                      onTap: () {
                        premium.changeDmChatColor(color);
                        setState(() {});
                      },
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: color,
                        child: profile.dmChatColor == color
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 16,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _section(
            context,
            title: 'Circles',
            icon: Icons.graphic_eq_rounded,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: profile.circlePasswordProtection,
                onChanged: (value) {
                  premium.setCirclePasswordProtection(value);
                  setState(() {});
                },
                title: const Text('Circle password protection'),
                subtitle: const Text(
                  'Protect private Circles with a password.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _section(
            context,
            title: 'Profile visibility',
            icon: Icons.visibility_rounded,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: profile.showProfileVisitors,
                onChanged: (value) {
                  premium.setProfileVisitors(value);
                  setState(() {});
                },
                title: const Text('Profile visitors'),
                subtitle: const Text('See who visited your profile.'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _feature(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}
