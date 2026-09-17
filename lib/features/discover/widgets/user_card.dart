import 'package:flutter/material.dart';

class UserCard extends StatelessWidget {
  final String name;
  final String username;
  final String? status;
  final String bio;
  final List<String> interests;
  final VoidCallback? onTap;

  const UserCard({
    super.key,
    required this.name,
    required this.username,
    this.status,
    this.bio = '',
    this.interests = const [],
    this.onTap,
  });

  bool get isAvailable {
    final value = status?.trim().toLowerCase();
    return value == 'online' || value == 'available';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 27,
              child: Text(
                name.isNotEmpty
                    ? name[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            if (isAvailable)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green,
                    border: Border.all(
                      color: Theme.of(context).cardColor,
                      width: 2,
                    ),
                  ),
                ),
              ),
          ],
        ),
        title: Text(
          name.isNotEmpty ? name : 'Someone',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('@$username'),
              if (bio.trim().isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  bio,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (interests.isNotEmpty) ...[
                const SizedBox(height: 7),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: interests
                      .take(3)
                      .map(
                        (interest) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius:
                                BorderRadius.circular(10),
                          ),
                          child: Text(
                            interest,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme
                                  .onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (status != null &&
                  status!.trim().isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(
                  isAvailable
                      ? 'Available to talk'
                      : status!,
                  style: TextStyle(
                    fontSize: 12,
                    color: isAvailable
                        ? Colors.green.shade700
                        : scheme.onSurfaceVariant,
                    fontWeight: isAvailable
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ],
          ),
        ),
        trailing: FilledButton.icon(
          onPressed: onTap,
          icon: const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 17,
          ),
          label: const Text('Chat'),
        ),
      ),
    );
  }
}
