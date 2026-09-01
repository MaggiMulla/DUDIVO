import 'dart:io';

import 'package:flutter/material.dart';

class ProfileHeader extends StatelessWidget {
  final String name;
  final String username;
  final String? profileImagePath;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? badge;

  const ProfileHeader({
    super.key,
    required this.name,
    required this.username,
    this.profileImagePath,
    this.onTap,
    this.onLongPress,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage =
        profileImagePath != null &&
        profileImagePath!.trim().isNotEmpty &&
        File(profileImagePath!).existsSync();

    final initial = name.trim().isEmpty
        ? '?'
        : name.trim()[0].toUpperCase();

    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 50,
                backgroundImage:
                    hasImage ? FileImage(File(profileImagePath!)) : null,
                child: hasImage
                    ? null
                    : Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
              if (badge != null)
                Positioned(
                  right: -4,
                  bottom: -2,
                  child: Material(
                    color: Colors.transparent,
                    child: badge!,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          name,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 3),
        Text(
          username,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
