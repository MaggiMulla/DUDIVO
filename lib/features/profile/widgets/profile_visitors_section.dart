import 'package:flutter/material.dart';

import '../../../core/services/profile_visitor_service.dart';

class ProfileVisitorsSection extends StatefulWidget {
  final String profileUserId;
  final String viewerUserId;
  final bool viewerIsPremium;

  const ProfileVisitorsSection({
    super.key,
    required this.profileUserId,
    required this.viewerUserId,
    required this.viewerIsPremium,
  });

  @override
  State<ProfileVisitorsSection> createState() =>
      _ProfileVisitorsSectionState();
}

class _ProfileVisitorsSectionState extends State<ProfileVisitorsSection> {
  final ProfileVisitorService _visitors =
      ProfileVisitorService.instance;

  @override
  Widget build(BuildContext context) {
    final canView = _visitors.canViewVisitors(
      profileUserId: widget.profileUserId,
      viewerUserId: widget.viewerUserId,
      viewerIsPremium: widget.viewerIsPremium,
    );

    final visitors = _visitors.visibleVisitors(
      profileUserId: widget.profileUserId,
      viewerUserId: widget.viewerUserId,
      viewerIsPremium: widget.viewerIsPremium,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PROFILE VISITORS',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
            ),
            const SizedBox(height: 12),

            if (!canView)
              const Text(
                'Visitor history is available with Premium visibility access.',
              )
            else if (visitors.isEmpty)
              const Text('No profile visitors yet.')
            else
              ...visitors.map(
                (visitor) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    child: Icon(Icons.visibility_outlined),
                  ),
                  title: Text(visitor.visitorName),
                  subtitle: Text(_formatDate(visitor.visitedAt)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.day}/${local.month}/${local.year} • '
        '$hour:$minute $period';
  }
}
