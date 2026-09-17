import 'package:flutter/material.dart';

import '../../../core/models/compliment.dart';

class ProfileComplimentsSection extends StatelessWidget {
  final List<Compliment> compliments;
  final bool editable;
  final VoidCallback? onViewAll;

  const ProfileComplimentsSection({
    super.key,
    required this.compliments,
    this.editable = false,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    if (compliments.isEmpty) {
      return const SizedBox.shrink();
    }

    final visible = compliments.take(3).toList();

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.favorite_outline),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Compliments',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium,
                  ),
                ),
                if (onViewAll != null)
                  TextButton(
                    onPressed: onViewAll,
                    child: const Text('View all'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...visible.map(
              (compliment) => _ComplimentTile(
                compliment: compliment,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComplimentTile extends StatelessWidget {
  final Compliment compliment;

  const _ComplimentTile({
    required this.compliment,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            child: Text(
              compliment.senderName.isEmpty
                  ? '?'
                  : compliment.senderName
                      .trim()
                      .substring(0, 1)
                      .toUpperCase(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  compliment.senderName.isEmpty
                      ? 'Someone'
                      : compliment.senderName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(compliment.message),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
