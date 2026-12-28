import 'package:flutter/material.dart';

import '../../core/services/premium_service.dart';

class PremiumCustomizationPage extends StatefulWidget {
  const PremiumCustomizationPage({super.key});

  @override
  State<PremiumCustomizationPage> createState() =>
      _PremiumCustomizationPageState();
}

class _PremiumCustomizationPageState extends State<PremiumCustomizationPage> {
  final PremiumService service = PremiumService.instance;

  static const List<Color> _nameColors = [
    Colors.red,
    Colors.pink,
    Colors.deepPurple,
    Colors.indigo,
    Colors.blue,
    Colors.cyan,
    Colors.teal,
    Colors.green,
    Colors.lime,
    Colors.amber,
    Colors.orange,
    Colors.deepOrange,
  ];

  static const List<Color> _dmColors = [
    Colors.blue,
    Colors.indigo,
    Colors.deepPurple,
    Colors.purple,
    Colors.pink,
    Colors.red,
    Colors.orange,
    Colors.amber,
    Colors.green,
    Colors.teal,
    Colors.cyan,
  ];

  static const List<String> _avatarShapes = [
    'circle',
    'rounded',
    'square',
    'diamond',
  ];

  static const List<String> _badgeStyles = [
    'premium',
    'crown',
    'spark',
    'halo',
  ];

  void _setNameColor(Color color) {
    if (!service.isPremium) {
      _showPremiumMessage();
      return;
    }

    if (!service.canChangeNameColor) {
      final remaining = service.nameColorCooldown;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            remaining == null
                ? 'Name colour is currently unavailable.'
                : 'You can change your name colour again in '
                      '${remaining.inHours}h ${remaining.inMinutes % 60}m.',
          ),
        ),
      );
      return;
    }

    if (service.setPremiumNameColor(color)) {
      setState(() {});
    }
  }

  void _setDmColor(Color color) {
    if (!service.isPremium) {
      _showPremiumMessage();
      return;
    }

    if (service.setPremiumDmColor(color)) {
      setState(() {});
    }
  }

  void _showPremiumMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('This feature is available to Premium users.'),
      ),
    );
  }

  Widget _colourDot(
    Color color, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected
                  ? Theme.of(context).colorScheme.onSurface
                  : Colors.transparent,
              width: 3,
            ),
          ),
          child: selected
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
              : null,
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _nameColourSection() {
    final selected = service.profile.nameColor;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              'Name colour',
              service.canChangeNameColor
                  ? 'Change your display-name colour once every 24 hours.'
                  : 'Your next name-colour change is still on cooldown.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final color in _nameColors)
                  _colourDot(
                    color,
                    selected: selected?.toARGB32() == color.toARGB32(),
                    onTap: () => _setNameColor(color),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dmColourSection() {
    final selected = service.profile.dmChatColor;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              'DM chat colour',
              'Premium-only colour customization for your DMs.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final color in _dmColors)
                  _colourDot(
                    color,
                    selected: selected?.toARGB32() == color.toARGB32(),
                    onTap: () => _setDmColor(color),
                  ),
              ],
            ),
            if (selected != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    service.resetPremiumDmColor();
                    setState(() {});
                  },
                  child: const Text('Reset'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _avatarShapeSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              'Avatar shape',
              'Use a Premium profile-presentation style.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final shape in _avatarShapes)
                  ChoiceChip(
                    label: Text(shape[0].toUpperCase() + shape.substring(1)),
                    selected: service.profile.avatarShape == shape,
                    onSelected: (_) {
                      if (service.setAvatarShape(shape)) {
                        setState(() {});
                      } else {
                        _showPremiumMessage();
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _badgeStyleSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle(
              'Premium identity style',
              'Choose how your Premium identity is presented.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final style in _badgeStyles)
                  ChoiceChip(
                    label: Text(style[0].toUpperCase() + style.substring(1)),
                    selected: service.profile.badgeStyle == style,
                    onSelected: (_) {
                      if (service.setBadgeStyle(style)) {
                        setState(() {});
                      } else {
                        _showPremiumMessage();
                      }
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _voiceRoomProtectionSection() {
    final enabled = service.profile.circlePasswordProtection;

    return Card(
      child: SwitchListTile(
        value: enabled,
        onChanged: (value) {
          if (service.setVoiceRoomPasswordProtection(value)) {
            setState(() {});
          } else {
            _showPremiumMessage();
          }
        },
        title: const Text('V.R password protection'),
        subtitle: const Text(
          'Premium users can protect their V.Rs with a password.',
        ),
      ),
    );
  }

  Widget _visitorSection() {
    final enabled = service.profile.showProfileVisitors;

    return Card(
      child: SwitchListTile(
        value: enabled,
        onChanged: (value) {
          if (service.setProfileVisitors(value)) {
            setState(() {});
          } else {
            _showPremiumMessage();
          }
        },
        title: const Text('Profile visitors'),
        subtitle: const Text(
          'Show profile-visitor information to Premium users.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Premium Customization')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _nameColourSection(),
          const SizedBox(height: 12),
          _dmColourSection(),
          const SizedBox(height: 12),
          _avatarShapeSection(),
          const SizedBox(height: 12),
          _badgeStyleSection(),
          const SizedBox(height: 12),
          _voiceRoomProtectionSection(),
          const SizedBox(height: 12),
          _visitorSection(),
        ],
      ),
    );
  }
}
