import 'package:flutter/material.dart';

import '../../core/models/voice_room_membership.dart';
import '../../core/services/voice_room_governance_service.dart';

class VoiceRoomStoryPage extends StatefulWidget {
  final String roomId;
  final String roomName;

  final String userId;
  final String userName;

  final VoiceRoomMembership? membership;

  final bool isOwnStory;

  const VoiceRoomStoryPage({
    super.key,
    required this.roomId,
    required this.roomName,
    required this.userId,
    required this.userName,
    required this.membership,
    this.isOwnStory = false,
  });

  @override
  State<VoiceRoomStoryPage> createState() => _VoiceRoomStoryPageState();
}

class _VoiceRoomStoryPageState extends State<VoiceRoomStoryPage> {
  final governance = VoiceRoomGovernanceService.instance;

  String _date(DateTime value) {
    final dd = value.day.toString().padLeft(2, '0');
    final mm = value.month.toString().padLeft(2, '0');
    final yy = (value.year % 100).toString().padLeft(2, '0');

    return '$dd/$mm/$yy';
  }

  @override
  Widget build(BuildContext context) {
    final membership = widget.membership;

    final privacy = governance.storyPrivacy(
      roomId: widget.roomId,
      userId: widget.userId,
    );

    final relationshipVisible =
        widget.isOwnStory || privacy.showRelationshipMilestones;

    final contributionVisible =
        widget.isOwnStory || privacy.showContributionMilestones;

    final milestones =
        membership?.story ?? const <VoiceRoomMembershipMilestone>[];

    return Scaffold(
      appBar: AppBar(title: const Text('V.R STORY')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            widget.userName,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(widget.roomName, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 28),

          if (relationshipVisible) ...[
            _section(context, title: 'RELATIONSHIP'),
            _milestoneList(
              milestones
                  .where(
                    (item) =>
                        item.type.name.contains('discover') ||
                        item.type.name.contains('claim') ||
                        item.type.name.contains('anniversary'),
                  )
                  .toList(),
              empty: 'This part of the journey is private.',
            ),
          ],

          if (contributionVisible) ...[
            const SizedBox(height: 24),
            _section(context, title: 'CONTRIBUTION'),
            _milestoneList(
              milestones
                  .where(
                    (item) =>
                        item.type.name.contains('host') ||
                        item.type.name.contains('team'),
                  )
                  .toList(),
              empty: 'No public contribution milestones yet.',
            ),
          ],

          if (widget.isOwnStory) ...[
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 12),
            Text(
              'STORY PRIVACY',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),

            SwitchListTile(
              value: privacy.showRelationshipMilestones,
              title: const Text('Relationship milestones'),
              subtitle: const Text(
                'First discovered, Place claimed and anniversaries',
              ),
              onChanged: (value) {
                governance.updateStoryPrivacy(
                  roomId: widget.roomId,
                  userId: widget.userId,
                  relationship: value,
                );
                setState(() {});
              },
            ),

            SwitchListTile(
              value: privacy.showContributionMilestones,
              title: const Text('Contribution milestones'),
              subtitle: const Text('First hosted and V.R Team history'),
              onChanged: (value) {
                governance.updateStoryPrivacy(
                  roomId: widget.roomId,
                  userId: widget.userId,
                  contribution: value,
                );
                setState(() {});
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _section(BuildContext context, {required String title}) {
    return Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w900),
    );
  }

  Widget _milestoneList(
    List<VoiceRoomMembershipMilestone> items, {
    required String empty,
  }) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(empty),
      );
    }

    return Column(
      children: items.map((item) {
        final icon = _icon(item.type.name);

        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Text(icon, style: const TextStyle(fontSize: 24)),
          title: Text(
            _title(item.type.name),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(_date(item.happenedAt)),
        );
      }).toList(),
    );
  }

  String _icon(String type) {
    final value = type.toLowerCase();

    if (value.contains('discover')) return '🫧';
    if (value.contains('claim')) return '❤️';
    if (value.contains('anniversary')) return '🎉';
    if (value.contains('host')) return '🎙️';
    if (value.contains('team')) return '🛡️';

    return '✨';
  }

  String _title(String type) {
    final value = type.toLowerCase();

    if (value.contains('discover')) {
      return 'First discovered';
    }

    if (value.contains('claim')) {
      return 'Place claimed';
    }

    if (value.contains('anniversary')) {
      return 'One year here';
    }

    if (value.contains('host')) {
      return 'First hosted';
    }

    if (value.contains('team')) {
      return 'Became V.R Team';
    }

    return type;
  }
}
