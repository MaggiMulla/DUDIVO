import 'package:flutter/material.dart';

import '../../../core/models/voice_room_membership.dart';

class VoiceRoomIdentityPrivacySheet extends StatefulWidget {
  final VoiceRoomMembership membership;
  final ValueChanged<bool> onChanged;

  const VoiceRoomIdentityPrivacySheet({
    super.key,
    required this.membership,
    required this.onChanged,
  });

  @override
  State<VoiceRoomIdentityPrivacySheet> createState() =>
      _VoiceRoomIdentityPrivacySheetState();
}

class _VoiceRoomIdentityPrivacySheetState
    extends State<VoiceRoomIdentityPrivacySheet> {
  late bool showClaimedDate;

  @override
  void initState() {
    super.initState();
    showClaimedDate = widget.membership.showClaimedDate;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'V.R IDENTITY',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: showClaimedDate,
              title: const Text('Show Place claimed date'),
              subtitle: const Text(
                'When hidden, only the V.R Owner can see your claimed date.',
              ),
              onChanged: (value) {
                setState(() {
                  showClaimedDate = value;
                });
                widget.onChanged(value);
              },
            ),
          ],
        ),
      ),
    );
  }
}
