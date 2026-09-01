import 'package:flutter/material.dart';

import '../../../core/models/circle_membership.dart';

class CircleIdentityPrivacySheet extends StatefulWidget {
  final CircleMembership membership;
  final ValueChanged<bool> onChanged;

  const CircleIdentityPrivacySheet({
    super.key,
    required this.membership,
    required this.onChanged,
  });

  @override
  State<CircleIdentityPrivacySheet> createState() =>
      _CircleIdentityPrivacySheetState();
}

class _CircleIdentityPrivacySheetState
    extends State<CircleIdentityPrivacySheet> {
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
              'CIRCLE IDENTITY',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              value: showClaimedDate,
              title: const Text('Show Place claimed date'),
              subtitle: const Text(
                'When hidden, only the Circle Owner can see your claimed date.',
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
