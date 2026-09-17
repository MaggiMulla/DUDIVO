import os

author_identity_code = """import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/services/profile_service.dart';

class AuthorIdentity extends StatefulWidget {
  final String userId;
  final Widget Function(BuildContext context, UserProfile? profile) builder;

  const AuthorIdentity({super.key, required this.userId, required this.builder});

  @override
  State<AuthorIdentity> createState() => _AuthorIdentityState();
}

class _AuthorIdentityState extends State<AuthorIdentity> {
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AuthorIdentity oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final p = await ProfileService.instance.getProfile(widget.userId);
      if (mounted) setState(() => _profile = p);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, _profile);
  }
}

class IdentityAvatar extends StatelessWidget {
  final String? profileImagePath;
  final String fallbackName;
  final double radius;

  const IdentityAvatar({
    super.key,
    required this.profileImagePath,
    required this.fallbackName,
    this.radius = 21,
  });

  @override
  Widget build(BuildContext context) {
    final initial = fallbackName.trim().isEmpty ? '?' : fallbackName.trim()[0].toUpperCase();
    final hasImage = profileImagePath != null && profileImagePath!.trim().isNotEmpty;
    
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).colorScheme.primaryContainer,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.file(
              File(profileImagePath!),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                    fontSize: radius * 0.9,
                  ),
                ),
              ),
            )
          : Center(
              child: Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                  fontSize: radius * 0.9,
                ),
              ),
            ),
    );
  }
}
"""

os.makedirs('lib/features/community/widgets', exist_ok=True)
with open('lib/features/community/widgets/author_identity.dart', 'w') as f:
    f.write(author_identity_code)

print("Created author_identity.dart successfully!")
