// ignore_for_file: use_null_aware_elements
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/community_topic.dart';

import '../../core/models/user_profile.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/founder_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/services/visitor_service.dart';
import '../settings/settings_page.dart';
import 'widgets/dudivo_profile_badge.dart';

class ProfilePage extends StatefulWidget {
  final bool editable;

  /// Optional profile supplied directly by navigation.
  final UserProfile? initialProfile;

  /// Optional user ID for viewing another user's profile.
  ///
  /// When omitted, the signed-in user's profile is loaded.
  final String? profileUserId;

  const ProfilePage({
    super.key,
    this.editable = true,
    this.initialProfile,
    this.profileUserId,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final nameController = TextEditingController();
  final bioController = TextEditingController();
  final locationController = TextEditingController();
  final ageController = TextEditingController();
  final languagesController = TextEditingController();
  final interestsController = TextEditingController();

  UserProfile? profile;

  bool loading = true;
  bool saving = false;
  bool editing = false;
  bool availableForCalls = true;

  String? selectedProfileImagePath;
  bool profileImageChanged = false;

  int _visitorCount = 0;
  bool _loadingVisitors = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> _initializeVisitorTracking(UserProfile current) async {
    final currentUserId = AuthService.instance.currentUser?.uid;

    final profileId = current.id.trim();

    if (profileId.isEmpty) {
      return;
    }

    if (mounted) {
      setState(() {
        _loadingVisitors = true;
      });
    }

    try {
      final isOwnProfile = currentUserId != null && currentUserId == profileId;

      if (currentUserId != null && currentUserId.isNotEmpty && !isOwnProfile) {
        VisitorService.recordVisit(
          profileUserId: profileId,
          visitorUserId: currentUserId,
        );
      }

      if (isOwnProfile) {
        await VisitorService.initializeCurrentUser();
      }

      final records = await VisitorService.loadVisitorsFor(profileId);

      if (!mounted) {
        return;
      }

      setState(() {
        _visitorCount = records.length;
      });
    } catch (_) {
      // Visitor tracking must never interrupt profile viewing.
    } finally {
      if (mounted) {
        setState(() {
          _loadingVisitors = false;
        });
      }
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    bioController.dispose();
    locationController.dispose();
    ageController.dispose();
    languagesController.dispose();
    interestsController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      UserProfile? loaded = widget.initialProfile;

      if (loaded == null) {
        final userId =
            widget.profileUserId ?? AuthService.instance.currentUser?.uid;

        if (userId == null || userId.trim().isEmpty) {
          return;
        }

        // Own profile: ensure it exists.
        if (widget.profileUserId == null) {
          final user = AuthService.instance.currentUser;

          loaded = await ProfileService.instance.ensureProfile(
            displayName: user?.displayName,
          );
        } else {
          // Another user's profile: never create it locally.
          loaded = await ProfileService.instance.getProfile(userId);
        }
      }

      if (loaded == null) {
        return;
      }

      // Generate a DUDIVO Code only for the signed-in user's own profile.
      final isOwnProfile = loaded.id == AuthService.instance.currentUser?.uid;

      var resolvedProfile = loaded;

      if (isOwnProfile && loaded.profileCode.trim().isEmpty) {
        final profileCode = _generateProfileCode(loaded.id);

        resolvedProfile = loaded.copyWith(profileCode: profileCode);

        await ProfileService.instance.saveProfile(resolvedProfile);
      }

      if (!mounted) {
        return;
      }

      _applyProfile(resolvedProfile);

      await _initializeVisitorTracking(resolvedProfile);

      setState(() {
        profile = resolvedProfile;
        availableForCalls = resolvedProfile.availableForCalls;
      });
    } catch (error) {
      if (mounted) {
        showMessage('Could not load profile: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  void _applyProfile(UserProfile value) {
    nameController.text = value.displayName;
    bioController.text = value.bio ?? '';
    locationController.text = value.location ?? '';
    ageController.text = value.age?.toString() ?? '';
    languagesController.text = value.languages.join(', ');
    interestsController.text = value.interests.join(', ');
    selectedProfileImagePath = value.profileImagePath;
    profileImageChanged = false;
  }

  String _generateProfileCode(String id) {
    final normalized = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();

    final source = normalized.isEmpty
        ? DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()
        : normalized;

    final padded = (source * 3).substring(
      0,
      source.length * 3 >= 8 ? 8 : source.length * 3,
    );

    final safe = padded.padRight(8, 'X');

    return '${safe.substring(0, 4)}-${safe.substring(4, 8)}';
  }

  Future<void> _changeProfilePicture() async {
    if (!widget.editable || saving) {
      return;
    }

    try {
      final picker = ImagePicker();

      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 1400,
      );

      if (picked == null) {
        return;
      }

      final source = File(picked.path);

      if (!await source.exists()) {
        showMessage('The selected image could not be found.');
        return;
      }

      final directory = await getApplicationDocumentsDirectory();
      final avatarDirectory = Directory('${directory.path}/profile_images');

      if (!await avatarDirectory.exists()) {
        await avatarDirectory.create(recursive: true);
      }

      final extension = _fileExtension(picked.path);
      final filename =
          'avatar_${DateTime.now().millisecondsSinceEpoch}$extension';

      final destination = File('${avatarDirectory.path}/$filename');

      await source.copy(destination.path);

      final previousPath = selectedProfileImagePath;

      if (!mounted) {
        return;
      }

      setState(() {
        selectedProfileImagePath = destination.path;
        profileImageChanged = true;
      });

      if (previousPath != null &&
          previousPath.trim().isNotEmpty &&
          previousPath != destination.path) {
        await _deleteLocalProfileImage(previousPath);
      }
    } catch (error) {
      if (mounted) {
        showMessage('Could not update profile picture: $error');
      }
    }
  }

  Future<void> _removeProfilePicture() async {
    final existingPath = selectedProfileImagePath;

    if (existingPath == null || existingPath.trim().isEmpty) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove profile picture?'),
          content: const Text(
            'Your profile will use your name initial instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) {
      return;
    }

    await _deleteLocalProfileImage(existingPath);

    if (!mounted) {
      return;
    }

    setState(() {
      selectedProfileImagePath = null;
      profileImageChanged = true;
    });
  }

  Future<void> _showProfilePictureOptions() async {
    if (!widget.editable || saving) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final hasImage =
            selectedProfileImagePath != null &&
            selectedProfileImagePath!.trim().isNotEmpty;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Wrap(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.photo_library_outlined),
                  ),
                  title: Text(
                    hasImage
                        ? 'Change profile picture'
                        : 'Choose profile picture',
                  ),
                  subtitle: const Text('Select an image from your gallery'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _changeProfilePicture();
                  },
                ),
                if (hasImage)
                  ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.delete_outline),
                    ),
                    title: const Text('Remove profile picture'),
                    subtitle: const Text('Use your name initial instead'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _removeProfilePicture();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _deleteLocalProfileImage(String path) async {
    try {
      final file = File(path);

      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Old local avatar files should never block profile updates.
    }
  }

  String _fileExtension(String path) {
    final normalized = path.trim();
    final dot = normalized.lastIndexOf('.');

    if (dot == -1 || dot == normalized.length - 1) {
      return '.jpg';
    }

    final extension = normalized.substring(dot).toLowerCase();

    if (extension.length > 8) {
      return '.jpg';
    }

    return extension;
  }

  List<String> parseList(String value) {
    return value
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> save() async {
    final current = profile;

    if (current == null || saving) {
      return;
    }

    final name = nameController.text.trim();

    if (name.isEmpty) {
      showMessage('Display name cannot be empty.');
      return;
    }

    int? age;

    if (ageController.text.trim().isNotEmpty) {
      age = int.tryParse(ageController.text.trim());

      if (age == null || age < 13 || age > 120) {
        showMessage('Enter a valid age.');
        return;
      }
    }

    setState(() {
      saving = true;
    });

    try {
      final updated = current.copyWith(
        displayName: name,
        bio: bioController.text.trim().isEmpty
            ? null
            : bioController.text.trim(),
        location: locationController.text.trim().isEmpty
            ? null
            : locationController.text.trim(),
        age: age,
        languages: parseList(languagesController.text),
        interests: parseList(interestsController.text),
        availableForCalls: availableForCalls,
        avatarUrl: selectedProfileImagePath,
        profileImagePath: selectedProfileImagePath,
        profileCode: current.profileCode.trim().isEmpty
            ? _generateProfileCode(current.id)
            : current.profileCode,
      );

      await ProfileService.instance.saveProfile(updated);

      if (!mounted) {
        return;
      }

      setState(() {
        profile = updated;
        editing = false;
        selectedProfileImagePath = updated.profileImagePath;
        profileImageChanged = false;
      });

      _applyProfile(updated);

      showMessage('Profile updated.');
    } catch (error) {
      showMessage('Could not save profile: $error');
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  void _cancelEditing() {
    final current = profile;

    if (current == null) {
      return;
    }

    _applyProfile(current);

    setState(() {
      editing = false;
      availableForCalls = current.availableForCalls;
      selectedProfileImagePath = current.profileImagePath;
      profileImageChanged = false;
    });
  }

  Future<void> _openSettings() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsPage()));
  }

  void showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Widget _profileBadge(UserProfile current, {double size = 38}) {
    if (current.founder) {
      return DudivoProfileBadge(style: 'founder', size: size);
    }

    return DudivoProfileBadge(style: _badgeStyleFor(current), size: size);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final current = profile;

    if (current == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: Text('Profile unavailable')),
      );
    }

    final theme = Theme.of(context);
    final isOwnProfile = current.id == AuthService.instance.currentUser?.uid;
    final canEdit = widget.editable && isOwnProfile;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Profile',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.3),
        ),
        actions: [
          if (canEdit && !editing)
            IconButton(
              tooltip: 'Edit profile',
              onPressed: () {
                setState(() {
                  editing = true;
                });
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          if (canEdit && !editing)
            IconButton(
              tooltip: 'Settings',
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          if (editing)
            TextButton(
              onPressed: saving ? null : _cancelEditing,
              child: const Text('Cancel'),
            ),
        ],
      ),
      body: SafeArea(
        child: editing
            ? _buildEditor(context, current)
            : RefreshIndicator(
                onRefresh: load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    _ModernProfileHero(
                      profile: current,
                      editable: canEdit,
                      profileImagePath: current.profileImagePath,
                      onProfilePictureTap: canEdit
                          ? _showProfilePictureOptions
                          : null,
                      badge: _profileBadge(current, size: 42),
                    ),

                    if ((current.bio ?? '').trim().isNotEmpty)
                      _ModernProfileSection(
                        title: 'About',
                        icon: Icons.auto_awesome_outlined,
                        child: Text(
                          current.bio!.trim(),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.55,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                    if ((current.bio ?? '').trim().isNotEmpty)
                      const SizedBox(height: 14),

                    if (current.interests.isNotEmpty)
                      _ModernProfileSection(
                        title: 'Interests',
                        icon: Icons.interests_outlined,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: current.interests
                              .map(
                                (item) =>
                                    _ModernTag(icon: Icons.circle, label: item),
                              )
                              .toList(),
                        ),
                      ),

                    if (current.interests.isNotEmpty)
                      const SizedBox(height: 14),

                    if (current.languages.isNotEmpty ||
                        (current.location ?? '').trim().isNotEmpty ||
                        current.age != null)
                      _ModernProfileSection(
                        title: 'About me',
                        icon: Icons.person_outline_rounded,
                        child: Column(
                          children: [
                            if (current.age != null)
                              _ModernDetailTile(
                                icon: Icons.cake_outlined,
                                title: 'Age',
                                value: '${current.age}',
                              ),
                            if ((current.location ?? '').trim().isNotEmpty)
                              _ModernDetailTile(
                                icon: Icons.location_on_outlined,
                                title: 'Location',
                                value: current.location!.trim(),
                              ),
                            if (current.languages.isNotEmpty)
                              _ModernDetailTile(
                                icon: Icons.translate_rounded,
                                title: 'Languages',
                                value: current.languages.join(' • '),
                              ),
                          ],
                        ),
                      ),

                    if (current.languages.isNotEmpty ||
                        (current.location ?? '').trim().isNotEmpty ||
                        current.age != null)
                      const SizedBox(height: 14),

                    _ModernProfileSection(
                      title: 'Activity',
                      icon: Icons.insights_outlined,
                      child: Row(
                        children: [
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.forum_outlined,
                              label: 'Posts',
                              value:
                                  '${AppRepository.instance.communityTopics.where((t) => t.creatorId == current.id).length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.graphic_eq_rounded,
                              label: 'Circles',
                              value:
                                  '${AppRepository.instance.communityTopics.where((t) => t.isCircle && t.creatorId == current.id).length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.favorite_border_rounded,
                              label: 'Favorites',
                              value:
                                  '${AppRepository.instance.favoriteTopics.length}',
                            ),
                          ),
                          Expanded(
                            child: _ModernActivityTile(
                              icon: Icons.person_add_alt_1_outlined,
                              label: 'Echoes',
                              value: '${current.echoCount}',
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    _ProfilePostsSection(profileId: current.id),

                    const SizedBox(height: 14),

                    if (_resolvedBadges(current).isNotEmpty)
                      _UnlockedBadgesGrid(current),

                    if (isOwnProfile) _PrivateInsightsCard(current),

                    _buildVisitorsCard(current),

                    if (current.founder) ...[
                      const SizedBox(height: 14),
                      _buildFounderIdentityCard(current),
                    ],

                    if (current.premium) ...[
                      const SizedBox(height: 14),
                      _PremiumIdentityCard(),
                    ],

                    const SizedBox(height: 18),

                    if (canEdit)
                      OutlinedButton.icon(
                        onPressed: _openSettings,
                        icon: const Icon(Icons.settings_outlined),
                        label: const Text('Profile settings'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  String _badgeStyleFor(UserProfile current) {
    if (FounderService.instance.isFounder(current)) {
      return 'founder';
    }

    if (current.premium) {
      return 'halo';
    }

    return 'orbit';
  }

  List<String> _resolvedBadges(UserProfile current) {
    return FounderService.instance.resolvedBadges(current);
  }

  Widget _buildVisitorsCard(UserProfile current) {
    final isOwnProfile = current.id == AuthService.instance.currentUser?.uid;

    if (!isOwnProfile) {
      return const SizedBox.shrink();
    }

    return _InfoCard(
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.12),
            ),
            child: Icon(
              Icons.visibility_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Profile visitors',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  _visitorCount == 0
                      ? 'No visitors yet'
                      : '$_visitorCount ${_visitorCount == 1 ? 'person has' : 'people have'} visited your profile',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (_loadingVisitors)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(
              Icons.visibility_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
        ],
      ),
    );
  }

  Widget _buildFounderIdentityCard(UserProfile current) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFC107), Color(0xFFFF8F00)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Color(0x33FFA000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const DudivoProfileBadge(style: 'founder', size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FounderService.instance.identityTitle(current),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  FounderService.instance.identityDescription(current),
                  style: const TextStyle(color: Colors.white, height: 1.35),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.workspace_premium_rounded,
            color: Colors.white,
            size: 28,
          ),
        ],
      ),
    );
  }

  Widget _buildEditor(BuildContext context, UserProfile current) {
    final previewName = nameController.text.trim().isEmpty
        ? current.displayName
        : nameController.text.trim();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
      children: [
        _ModernEditorHero(
          name: previewName,
          profileImagePath: selectedProfileImagePath,
          badge: _profileBadge(current, size: 38),
          onTap: _showProfilePictureOptions,
        ),

        const SizedBox(height: 20),

        _EditorSection(
          title: 'Your identity',
          child: Column(
            children: [
              TextField(
                controller: nameController,
                enabled: widget.editable && !saving,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Display name',
                  prefixIcon: const Icon(Icons.person_outline),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _EditorSection(
          title: 'Personal expression',
          child: Column(
            children: [
              TextField(
                controller: bioController,
                enabled: widget.editable && !saving,
                maxLines: 5,
                maxLength: 240,
                decoration: InputDecoration(
                  labelText: 'Bio',
                  hintText: 'Tell people something about you...',
                  alignLabelWithHint: true,
                  prefixIcon: const Icon(Icons.edit_note_rounded),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ageController,
                enabled: widget.editable && !saving,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Age',
                  prefixIcon: const Icon(Icons.cake_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationController,
                enabled: widget.editable && !saving,
                decoration: InputDecoration(
                  labelText: 'Location',
                  prefixIcon: const Icon(Icons.location_on_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _EditorSection(
          title: 'Languages & interests',
          child: Column(
            children: [
              TextField(
                controller: languagesController,
                enabled: widget.editable && !saving,
                decoration: InputDecoration(
                  labelText: 'Languages',
                  hintText: 'English, Hindi, Bengali',
                  prefixIcon: const Icon(Icons.translate_rounded),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: interestsController,
                enabled: widget.editable && !saving,
                decoration: InputDecoration(
                  labelText: 'Interests',
                  hintText: 'Music, gaming, travel',
                  prefixIcon: const Icon(Icons.interests_outlined),
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _EditorSection(
          title: 'Voice availability',
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text(
              'Available for conversations',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Let your profile show that you are open to voice conversations.',
            ),
            value: availableForCalls,
            onChanged: widget.editable && !saving
                ? (value) {
                    setState(() {
                      availableForCalls = value;
                    });
                  }
                : null,
          ),
        ),

        const SizedBox(height: 24),

        FilledButton.icon(
          onPressed: saving ? null : save,
          icon: saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_rounded),
          label: Text(saving ? 'Saving...' : 'Save profile'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
        ),
      ],
    );
  }
}

class _PremiumIdentityCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const DudivoProfileBadge(style: 'halo', size: 40),
        title: const Text(
          'DUDIVO Premium',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        subtitle: const Text('Your premium identity is active.'),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final Widget child;

  const _InfoCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _EditorSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _EditorSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _ModernProfileHero extends StatelessWidget {
  final UserProfile profile;
  final bool editable;
  final String? profileImagePath;
  final VoidCallback? onProfilePictureTap;
  final Widget badge;

  const _ModernProfileHero({
    required this.profile,
    required this.editable,
    required this.profileImagePath,
    required this.onProfilePictureTap,
    required this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final initial = profile.displayName.trim().isEmpty
        ? 'D'
        : profile.displayName.trim().characters.first.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surfaceContainerHighest.withValues(alpha: .72),
            scheme.primaryContainer.withValues(alpha: .28),
          ],
        ),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(32),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onProfilePictureTap,
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: profile.profileCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Profile code copied: ${profile.profileCode}',
                        ),
                      ),
                    );
                  },
                  child: SizedBox(
                    width: 112,
                    height: 112,
                    child:
                        profileImagePath != null &&
                            profileImagePath!.trim().isNotEmpty
                        ? Image.file(
                            File(profileImagePath!),
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _InitialAvatar(name: initial),
                          )
                        : _InitialAvatar(name: initial),
                  ),
                ),
              ),
              Positioned(bottom: -9, right: -7, child: badge),
              Positioned(
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    profile.profileCode,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              if (profile.isOnline)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 3),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.6,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  editable ? 'Your voice, your space.' : 'DUDIVO profile',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      profile.availableForCalls
                          ? Icons.graphic_eq_rounded
                          : Icons.graphic_eq_outlined,
                      size: 17,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        profile.availableForCalls
                            ? 'Open to conversations'
                            : 'Not taking conversations',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernEditorHero extends StatelessWidget {
  final String name;
  final String? profileImagePath;
  final Widget badge;
  final VoidCallback onTap;

  const _ModernEditorHero({
    required this.name,
    required this.profileImagePath,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;

    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 156,
              height: 156,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: primary.withValues(alpha: 0.65),
                  width: 4,
                ),
                boxShadow: [
                  BoxShadow(
                    color: primary.withValues(alpha: 0.20),
                    blurRadius: 28,
                  ),
                ],
              ),
              padding: const EdgeInsets.all(4),
              child: Material(
                color: theme.colorScheme.surfaceContainerHighest,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child:
                      profileImagePath != null &&
                          profileImagePath!.trim().isNotEmpty
                      ? Image.file(
                          File(profileImagePath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _InitialAvatar(name: name),
                        )
                      : _InitialAvatar(name: name),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 6,
              child: Material(
                color: primary,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(bottom: -8, child: badge),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          name,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Profile Studio is available from your photo',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _InitialAvatar extends StatelessWidget {
  final String name;

  const _InitialAvatar({required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = name.trim().isEmpty
        ? 'D'
        : name.trim().characters.first.toUpperCase();

    return Container(
      color: theme.colorScheme.primaryContainer,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: theme.textTheme.displaySmall?.copyWith(
          fontWeight: FontWeight.w900,
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _ProfilePostsSection extends StatefulWidget {
  final String profileId;

  const _ProfilePostsSection({required this.profileId});

  @override
  State<_ProfilePostsSection> createState() => _ProfilePostsSectionState();
}

class _ProfilePostsSectionState extends State<_ProfilePostsSection> {
  final repository = AppRepository.instance;

  Future<void> _delete(CommunityTopic topic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text('This removes the post and its comments.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await repository.deleteCommunityTopic(topic.id);

    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final posts = repository.communityTopics
        .where((topic) => topic.creatorId == widget.profileId)
        .toList();

    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .42),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.forum_outlined,
                  size: 19,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  'Your conversations',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${posts.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (posts.isEmpty)
            const Text(
              'Your feed posts will appear here. '
              'Start a conversation from Home.',
            )
          else
            ...posts
                .take(8)
                .map(
                  (topic) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Material(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(17),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(13, 11, 6, 11),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (topic.content.isNotEmpty)
                                    Text(
                                      topic.content,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${topic.comments} comments • '
                                    '${topic.likes} likes',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'delete') {
                                  _delete(topic);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem<String>(
                                  value: 'delete',
                                  child: Text('Delete post'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

class _ModernProfileSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _ModernProfileSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.48,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.38),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _ModernDetailTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _ModernDetailTile({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ModernTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.20),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 7, color: theme.colorScheme.primary),
          const SizedBox(width: 7),
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernActivityTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ModernActivityTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Icon(icon, size: 21, color: theme.colorScheme.primary),
        const SizedBox(height: 7),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _UnlockedBadgesGrid extends StatelessWidget {
  final UserProfile profile;
  const _UnlockedBadgesGrid(this.profile);

  @override
  Widget build(BuildContext context) {
    final badgeStrings = FounderService.instance.resolvedBadges(profile);
    if (badgeStrings.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.military_tech_outlined,
              color: theme.colorScheme.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              'Unlocked Badges',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            Text(
              '${badgeStrings.length} earned',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.8,
          ),
          itemCount: badgeStrings.length,
          itemBuilder: (context, index) {
            final badge = badgeStrings[index];
            return _BadgeCard(name: badge);
          },
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  final String name;
  const _BadgeCard({required this.name});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    IconData icon = Icons.workspace_premium_outlined;
    String desc = 'Earned badge';
    Color color = theme.colorScheme.primary;

    if (name.toLowerCase().contains('founder')) {
      icon = Icons.workspace_premium_rounded;
      desc = 'Early voice pioneer';
      color = Colors.amber;
    } else if (name.toLowerCase().contains('maestro')) {
      icon = Icons.equalizer_rounded;
      desc = 'Acoustic curator';
      color = theme.colorScheme.secondary;
    } else if (name.toLowerCase().contains('host')) {
      icon = Icons.podcasts_rounded;
      desc = 'Vibrant circles';
      color = Colors.green;
    }

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivateInsightsCard extends StatelessWidget {
  final UserProfile profile;
  const _PrivateInsightsCard(this.profile);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Private Voice Insights',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Visible only to you',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Confidential',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _InsightRow(
            icon: Icons.favorite_rounded,
            title: 'Appreciations',
            value: '1,240',
            color: scheme.tertiary,
          ),
          const SizedBox(height: 8),
          _InsightRow(
            icon: Icons.phone_in_talk_rounded,
            title: 'Calls Hosted',
            value: '42 sessions',
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color color;

  const _InsightRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: color,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
