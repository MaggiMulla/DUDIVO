import 'package:flutter/material.dart';

import '../../core/services/voice_room_governance_service.dart';

class VoiceRoomBanAppealPage extends StatefulWidget {
  final String roomId;
  final String roomName;

  final String userId;
  final String userName;

  const VoiceRoomBanAppealPage({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.userId,
    required this.userName,
  });

  @override
  State<VoiceRoomBanAppealPage> createState() => _VoiceRoomBanAppealPageState();
}

class _VoiceRoomBanAppealPageState extends State<VoiceRoomBanAppealPage> {
  final controller = TextEditingController();
  final governance = VoiceRoomGovernanceService.instance;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _submit() {
    final appeal = governance.submitAppeal(
      roomId: widget.roomId,
      roomName: widget.roomName,
      userId: widget.userId,
      userName: widget.userName,
      explanation: controller.text,
    );

    if (appeal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to send appeal. You may already have one pending.',
          ),
        ),
      );
      return;
    }

    Navigator.pop(context);

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Appeal sent to V.R Team.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('BAN APPEAL')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.roomName,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            const Text(
              'Tell the V.R Team why you believe your ban should be reconsidered.',
            ),
            const SizedBox(height: 24),
            Expanded(
              child: TextField(
                controller: controller,
                expands: true,
                maxLines: null,
                minLines: null,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: 'Write your explanation...',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _submit, child: const Text('SEND APPEAL')),
          ],
        ),
      ),
    );
  }
}
