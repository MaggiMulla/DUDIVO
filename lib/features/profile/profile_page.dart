import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/data/app_repository.dart';
import '../../core/services/favourite_service.dart';
import '../../core/models/community_topic.dart';
import '../../core/models/user_profile.dart';
import '../../core/models/voice_room.dart';
import '../../core/services/voice_room_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/founder_service.dart';
import '../../core/services/profile_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/services/visitor_service.dart';
import '../community/community_topic_page.dart';
import '../rooms/voice_room_page.dart';
import '../settings/settings_page.dart';
import 'profile_navigation.dart';
import 'widgets/dudivo_profile_badge.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_studio_sheet.dart';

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

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin {
  final AppRepository repository = AppRepository.instance;

  final nameController = TextEditingController();
  final usernameController = TextEditingController();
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

  late final TabController _profileTabController;

  int _visitorCount = 0;
  bool _loadingVisitors = false;

  @override
  void initState() {
    super.initState();
    _profileTabController = TabController(length: 4, vsync: this);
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
    _profileTabController.dispose();
    nameController.dispose();
    usernameController.dispose();
    bioController.dispose();
    locationController.dispose();
    ageController.dispose();
    languagesController.dispose();
    interestsController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final currentUserId = AuthService.instance.currentUser?.uid;
      final requestedUserId =
          widget.profileUserId ?? widget.initialProfile?.id ?? currentUserId;

      if (requestedUserId == null || requestedUserId.trim().isEmpty) {
        return;
      }

      final isRequestedOwnProfile = requestedUserId == currentUserId;

      UserProfile? loaded;

      // Navigation-supplied profiles are trusted only for the owner.
      if (isRequestedOwnProfile) {
        loaded =
            widget.initialProfile ??
            await ProfileService.instance.ensureProfile(
              displayName: AuthService.instance.currentUser?.displayName,
            );
      } else {
        loaded = await ProfileService.instance.getProfile(requestedUserId);
      }

      if (loaded == null) return;

      final isOwnProfile = loaded.id == currentUserId;
      var resolvedProfile = loaded;

      if (isOwnProfile) {
        final accountName =
            AppRepository.instance.currentAccount?.name.trim() ?? '';
        final authName =
            AuthService.instance.currentUser?.displayName?.trim() ?? '';
        final fallbackName = accountName.isNotEmpty ? accountName : authName;
        final currentName = loaded.displayName.trim().toLowerCase();

        if (fallbackName.isNotEmpty &&
            (currentName.isEmpty ||
                currentName == 'user' ||
                currentName == 'dudivo user')) {
          resolvedProfile = loaded.copyWith(displayName: fallbackName);
          await ProfileService.instance.saveProfile(resolvedProfile);
        }
      }

      if (isOwnProfile && resolvedProfile.profileCode.trim().isEmpty) {
        final profileCode = _generateProfileCode(loaded.id);
        resolvedProfile = resolvedProfile.copyWith(profileCode: profileCode);
        await ProfileService.instance.saveProfile(resolvedProfile);
      }

      if (!mounted) return;

      _applyProfile(resolvedProfile);

      if (!resolvedProfile.privatePreview) {
        await _initializeVisitorTracking(resolvedProfile);
      }

      if (!mounted) return;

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

  Widget _buildPrivatePreview(UserProfile current) {
    final username = current.username?.trim() ?? '';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 36),
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundImage:
                  current.profileImagePath != null &&
                      current.profileImagePath!.trim().isNotEmpty
                  ? (current.profileImagePath!.startsWith('http')
                        ? NetworkImage(current.profileImagePath!)
                        : FileImage(File(current.profileImagePath!))
                              as ImageProvider)
                  : null,
              child:
                  current.profileImagePath == null ||
                      current.profileImagePath!.trim().isEmpty
                  ? const Icon(Icons.person_outline, size: 44)
                  : null,
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              current.displayName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (username.isNotEmpty) ...[
            const SizedBox(height: 6),
            Center(child: Text('@${username.replaceFirst('@', '')}')),
          ],
          const SizedBox(height: 28),
          const Icon(Icons.lock_outline, size: 34),
          const SizedBox(height: 10),
          const Center(
            child: Text(
              'Private profile',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'This user has chosen to keep their profile details private.',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _showSafetyActions,
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Safety options'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSafetyActions() async {
    final targetId = profile?.id;
    final reporterId = AuthService.instance.currentUser?.uid;

    if (targetId == null || reporterId == null || targetId == reporterId) {
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Report profile'),
              onTap: () => Navigator.pop(sheetContext, 'report'),
            ),
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Block user'),
              onTap: () => Navigator.pop(sheetContext, 'block'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;

    if (action == 'report') {
      await _reportProfile(targetId, reporterId);
    } else if (action == 'block') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Block this user?'),
          content: const Text(
            'You will no longer be able to interact with this user.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Block'),
            ),
          ],
        ),
      );

      if (confirmed == true && mounted) {
        SafetyService.instance.block(reporterId, targetId);
        showMessage('User blocked.');
      }
    }
  }

  Future<void> _reportProfile(String targetId, String reporterId) async {
    var selectedReason = SafetyService.reportReasons.isNotEmpty
        ? SafetyService.reportReasons.first
        : 'other';

    final detailsController = TextEditingController();

    try {
      final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Report profile'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedReason,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  items: SafetyService.reportReasons
                      .map(
                        (reason) => DropdownMenuItem(
                          value: reason,
                          child: Text(reason.replaceAll('_', ' ')),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() {
                        selectedReason = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: detailsController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Additional details (optional)',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Submit report'),
              ),
            ],
          ),
        ),
      );

      if (result != true || !mounted) return;

      await SafetyService.instance.report(
        userId: reporterId,
        reportedUserId: targetId,
        reason: selectedReason,
        details: detailsController.text,
      );

      if (mounted) showMessage('Report submitted.');
    } catch (error) {
      if (mounted) showMessage('Could not submit report: $error');
    } finally {
      detailsController.dispose();
    }
  }

  void _applyProfile(UserProfile value) {
    nameController.text = value.displayName;
    usernameController.text = value.username ?? '';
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
        username: usernameController.text.trim().isEmpty
            ? null
            : usernameController.text.trim(),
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

      await repository.saveProfile(updated);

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

  Future<void> _copyProfileIdentity() async {
    final current = profile;

    if (current == null) {
      return;
    }

    final username = current.username?.trim() ?? '';
    final handle = username.isEmpty ? '' : '@${username.replaceFirst('@', '')}';

    final identity = current.founder
        ? 'Founder'
        : current.premium
        ? 'Premium'
        : 'Member';

    final lines = <String>[
      current.displayName,
      if (handle.isNotEmpty) handle,
      'DUDIVO $identity',
      if (current.profileCode.trim().isNotEmpty)
        'DUDIVO Code: ${current.profileCode.trim()}',
    ];

    await Clipboard.setData(ClipboardData(text: lines.join('\n')));

    if (!mounted) {
      return;
    }

    HapticFeedback.selectionClick();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Profile identity copied'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _copyProfileCode() async {
    final current = profile;

    if (current == null) {
      return;
    }

    final code = current.profileCode.trim();

    if (code.isEmpty) {
      return;
    }

    await Clipboard.setData(ClipboardData(text: 'DUDIVO profile: $code'));

    if (!mounted) {
      return;
    }

    HapticFeedback.selectionClick();

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('DUDIVO Code copied'),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
      appBar: AppBar(
        title: Text(editing ? 'Edit profile' : 'Profile'),
        actions: [
          if (!editing && canEdit)
            IconButton(
              tooltip: 'Edit profile',
              onPressed: () {
                setState(() {
                  editing = true;
                });
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          if (!editing && canEdit)
            IconButton(
              tooltip: 'Copy profile identity',
              onPressed: _copyProfileIdentity,
              icon: const Icon(Icons.copy_outlined),
            ),
          if (!editing && !canEdit)
            IconButton(
              tooltip: 'Safety options',
              onPressed: _showSafetyActions,
              icon: const Icon(Icons.shield_outlined),
            ),
          if (!editing && canEdit)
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
      body: current.privatePreview
          ? _buildPrivatePreview(current)
          : SafeArea(
              child: editing
                  ? _buildEditor(context, current)
                  : RefreshIndicator(
                      onRefresh: load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                        children: [
                          ProfileHeader(
                            name: current.displayName,
                            username:
                                current.username == null ||
                                    current.username!.trim().isEmpty
                                ? '@dudivo'
                                : '@${current.username!.replaceFirst('@', '')}',
                            profileImagePath: current.profileImagePath,
                            onTap: () {
                              if (canEdit) {
                                ProfileStudioSheet.show(
                                  context,
                                  current,
                                  selectedProfileImagePath,
                                  (path) {
                                    if (!mounted) return;
                                    setState(() {
                                      selectedProfileImagePath = path;
                                      profileImageChanged = true;
                                    });
                                  },
                                );
                              }
                            },
                            onLongPress: _copyProfileCode,
                            badge: _profileBadge(current),
                          ),
                          const SizedBox(height: 18),
                          if (FounderService.instance.isFounder(current)) ...[
                            _buildFounderIdentityCard(current),
                            const SizedBox(height: 16),
                          ],
                          const SizedBox(height: 6),
                          _ProfileContentTabs(
                            controller: _profileTabController,
                            profile: current,
                          ),
                          _buildVisitorsCard(current),
                          const SizedBox(height: 16),
                          if (current.founder) ...[
                            const SizedBox(height: 16),
                            const _FounderIdentityCard(),
                          ],
                          if (current.premium) ...[
                            const SizedBox(height: 16),
                            _PremiumIdentityCard(),
                          ],
                          const SizedBox(height: 22),
                          _SectionLabel(title: 'About'),
                          const SizedBox(height: 10),
                          _InfoCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((current.bio ?? '').trim().isNotEmpty)
                                  Text(
                                    current.bio!,
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      height: 1.45,
                                    ),
                                  ),
                                if ((current.bio ?? '').trim().isNotEmpty)
                                  const SizedBox(height: 14),
                                _DetailRow(
                                  icon: Icons.alternate_email_rounded,
                                  label:
                                      current.username?.trim().isNotEmpty ==
                                          true
                                      ? '@${current.username!.replaceFirst('@', '')}'
                                      : 'Username not set',
                                ),
                                if (current.age != null)
                                  const Divider(height: 22),
                                if (current.age != null)
                                  _DetailRow(
                                    icon: Icons.cake_outlined,
                                    label: '${current.age} years old',
                                  ),
                                if ((current.gender ?? '').trim().isNotEmpty)
                                  const Divider(height: 22),
                                if ((current.gender ?? '').trim().isNotEmpty)
                                  _DetailRow(
                                    icon: Icons.person_outline_rounded,
                                    label: current.gender!,
                                  ),
                                if ((current.location ?? '').trim().isNotEmpty)
                                  const Divider(height: 22),
                                if ((current.location ?? '').trim().isNotEmpty)
                                  _DetailRow(
                                    icon: Icons.location_on_outlined,
                                    label: current.location!,
                                  ),
                                const Divider(height: 22),
                                _DetailRow(
                                  icon: current.isOnline
                                      ? Icons.circle_rounded
                                      : Icons.access_time_rounded,
                                  label: current.isOnline
                                      ? 'Online now'
                                      : 'Recently active',
                                ),
                                if (current.createdAt != null)
                                  const Divider(height: 22),
                                if (current.createdAt != null)
                                  _DetailRow(
                                    icon: Icons.calendar_month_outlined,
                                    label:
                                        'Member since ${current.createdAt!.year}',
                                  ),
                              ],
                            ),
                          ),
                          if (current.interests.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            _SectionLabel(
                              title: 'Interests',
                              trailing: '${current.interests.length}',
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: current.interests
                                  .map(
                                    (interest) => Chip(
                                      avatar: const Icon(
                                        Icons.interests_outlined,
                                        size: 17,
                                      ),
                                      label: Text(interest),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (current.languages.isNotEmpty) ...[
                            const SizedBox(height: 24),
                            _SectionLabel(title: 'Languages'),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: current.languages
                                  .map(
                                    (language) => Chip(
                                      avatar: const Icon(
                                        Icons.translate_rounded,
                                        size: 17,
                                      ),
                                      label: Text(language),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (canEdit) ...[
                            const SizedBox(height: 28),
                            OutlinedButton.icon(
                              onPressed: _openSettings,
                              icon: const Icon(Icons.settings_outlined),
                              label: const Text('Settings'),
                            ),
                          ],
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ProfileHeader(
                name: nameController.text.trim().isEmpty
                    ? current.displayName
                    : nameController.text.trim(),
                username: usernameController.text.trim().isEmpty
                    ? '@dudivo'
                    : '@${usernameController.text.replaceFirst('@', '')}',
                profileImagePath: selectedProfileImagePath,
                onTap: _showProfilePictureOptions,
                badge: _profileBadge(current, size: 34),
              ),
              Positioned(
                right: -4,
                top: 68,
                child: Material(
                  color: Theme.of(context).colorScheme.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _showProfilePictureOptions,
                    child: const Padding(
                      padding: EdgeInsets.all(9),
                      child: Icon(
                        Icons.camera_alt_outlined,
                        color: Colors.white,
                        size: 19,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _EditorSection(
          title: 'Identity',
          child: Column(
            children: [
              TextField(
                controller: nameController,
                enabled: widget.editable,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: usernameController,
                enabled: widget.editable,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.alternate_email),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _EditorSection(
          title: 'About you',
          child: Column(
            children: [
              TextField(
                controller: bioController,
                enabled: widget.editable,
                maxLines: 4,
                maxLength: 160,
                decoration: const InputDecoration(
                  labelText: 'Bio',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.edit_note_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ageController,
                enabled: widget.editable,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Age',
                  prefixIcon: Icon(Icons.cake_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationController,
                enabled: widget.editable,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  prefixIcon: Icon(Icons.location_on_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _EditorSection(
          title: 'Conversation preferences',
          child: Column(
            children: [
              TextField(
                controller: languagesController,
                enabled: widget.editable,
                decoration: const InputDecoration(
                  labelText: 'Languages',
                  hintText: 'English, Hindi, Bengali',
                  prefixIcon: Icon(Icons.translate_rounded),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: interestsController,
                enabled: widget.editable,
                decoration: const InputDecoration(
                  labelText: 'Interests',
                  hintText: 'Music, gaming, travel',
                  prefixIcon: Icon(Icons.interests_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
          label: Text(saving ? 'Saving...' : 'Save changes'),
        ),
      ],
    );
  }
}

class _ProfileContentTabs extends StatelessWidget {
  final TabController controller;
  final UserProfile profile;

  const _ProfileContentTabs({required this.controller, required this.profile});

  void _open(BuildContext context, int index) {
    final config = switch (index) {
      1 => ('V.R', 1),
      2 => ('Faves', 2),
      3 => ('Faved By', 3),
      _ => ('Posts', 0),
    };
    controller.index = index;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _ProfileCollectionPage(
          title: config.$1,
          profile: profile,
          type: config.$2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: TabBar(
        controller: controller,
        isScrollable: false,
        onTap: (index) => _open(context, index),
        labelStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        tabs: const [
          Tab(icon: Icon(Icons.grid_view_rounded, size: 20), text: 'Posts'),
          Tab(icon: Icon(Icons.graphic_eq_rounded, size: 20), text: 'V.R'),
          Tab(icon: Icon(Icons.star_rounded, size: 20), text: 'Faves'),
          Tab(icon: Icon(Icons.people_alt_rounded, size: 20), text: 'Faved By'),
        ],
      ),
    );
  }
}

class _ProfilePostsTab extends StatelessWidget {
  final UserProfile profile;

  const _ProfilePostsTab({required this.profile});

  @override
  Widget build(BuildContext context) {
    final repository = AppRepository.instance;
    final posts = repository.communityTopics
        .where((topic) => topic.creatorId == profile.id)
        .toList(growable: false);

    if (posts.isEmpty) {
      return const _ProfileTabEmptyState(
        icon: Icons.grid_view_rounded,
        title: 'No posts yet',
        message: 'Posts shared by this profile will appear here.',
      );
    }

    return Column(
      children: posts
          .map(
            (topic) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ProfileTopicTile(topic: topic),
            ),
          )
          .toList(),
    );
  }
}

class _ProfileFavouritesTab extends StatelessWidget {
  final UserProfile profile;
  const _ProfileFavouritesTab({required this.profile});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: FavouriteService.allFavouritesFor(profile.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: CircularProgressIndicator(),
            ),
          );
        }
        final ids = snapshot.data ?? const <String>[];
        if (ids.isEmpty) {
          return const _ProfileTabEmptyState(
            icon: Icons.star_border_rounded,
            title: 'No Faves yet',
            message: 'People you add to Faves will appear here.',
          );
        }
        return Column(
          children: ids
              .map(
                (userId) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ProfileUserTile(userId: userId),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _ProfileRoomsTab extends StatelessWidget {
  final UserProfile profile;

  const _ProfileRoomsTab({required this.profile});

  @override
  Widget build(BuildContext context) {
    final rooms =
        VoiceRoomService.instance.allRooms
            .where((room) => room.hostId == profile.id)
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (rooms.isEmpty) {
      return const _ProfileTabEmptyState(
        icon: Icons.graphic_eq_rounded,
        title: 'No V.R yet',
        message: 'Voice Rooms hosted by this profile will appear here.',
      );
    }

    return Column(
      children: rooms
          .map(
            (room) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ProfileRoomTile(room: room),
            ),
          )
          .toList(),
    );
  }
}

class _ProfileFavOfTab extends StatelessWidget {
  final UserProfile profile;

  const _ProfileFavOfTab({required this.profile});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: FavouriteService.allFavOfFor(profile.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: CircularProgressIndicator(),
            ),
          );
        }

        final ids = snapshot.data ?? const <String>[];

        if (ids.isEmpty) {
          return const _ProfileTabEmptyState(
            icon: Icons.auto_awesome_rounded,
            title: 'No Faved By yet',
            message: 'People who added this profile to Faves will appear here.',
          );
        }

        return Column(
          children: ids
              .map(
                (userId) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _ProfileUserTile(userId: userId),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _ProfileUserTile extends StatelessWidget {
  final String userId;
  const _ProfileUserTile({required this.userId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserProfile?>(
      future: ProfileService.instance.getProfile(userId),
      builder: (context, snapshot) {
        final profile = snapshot.data;
        final label = profile?.displayName.trim().isNotEmpty == true
            ? profile!.displayName.trim()
            : AppRepository.instance.getUserName(userId);
        return ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          leading: CircleAvatar(
            backgroundImage: profile?.profileImagePath != null
                ? FileImage(File(profile!.profileImagePath!))
                : null,
            child: profile?.profileImagePath == null
                ? Text(
                    label.trim().isEmpty ? '?' : label.trim()[0].toUpperCase(),
                  )
                : null,
          ),
          title: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => ProfileNavigation.open(context, userId),
        );
      },
    );
  }
}

class _ProfileCollectionPage extends StatelessWidget {
  final String title;
  final UserProfile profile;
  final int type;
  const _ProfileCollectionPage({
    required this.title,
    required this.profile,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final Widget child = switch (type) {
      1 => _ProfileRoomsTab(profile: profile),
      2 => _ProfileFavouritesTab(profile: profile),
      3 => _ProfileFavOfTab(profile: profile),
      _ => _ProfilePostsTab(profile: profile),
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [child],
      ),
    );
  }
}

class _ProfileTopicTile extends StatelessWidget {
  final CommunityTopic topic;

  const _ProfileTopicTile({required this.topic});

  void _open(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => CommunityTopicPage(topic: topic)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  topic.voicePath == null
                      ? Icons.article_outlined
                      : Icons.mic_rounded,
                  color: scheme.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (topic.title.trim().isNotEmpty)
                      Text(
                        topic.title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    if (topic.title.trim().isNotEmpty)
                      const SizedBox(height: 4),
                    Text(
                      topic.content.trim().isEmpty
                          ? 'Voice post'
                          : topic.content.trim(),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.3),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.favorite_border_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${topic.likes}',
                          style: theme.textTheme.labelSmall,
                        ),
                        const SizedBox(width: 12),
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${topic.comments}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileRoomTile extends StatelessWidget {
  final VoiceRoom room;

  const _ProfileRoomTile({required this.room});

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceRoomPage(title: 'V.R', roomId: room.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final live = room.status == VoiceRoomStatus.live;

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.graphic_eq_rounded, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      room.description.trim().isEmpty
                          ? 'Voice Room'
                          : room.description.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Icon(
                    live ? Icons.circle : Icons.history_rounded,
                    size: 12,
                    color: live ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    live ? 'LIVE' : 'Ended',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileTabEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _ProfileTabEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: scheme.primary),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _FounderIdentityCard extends StatelessWidget {
  const _FounderIdentityCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.tertiaryContainer,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: scheme.tertiary,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_awesome_rounded, color: scheme.onTertiary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'DUDIVO Founder',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Recognised as part of the founding DUDIVO community.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onTertiaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.verified_rounded, color: scheme.tertiary),
          ],
        ),
      ),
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

class _SectionLabel extends StatelessWidget {
  final String title;
  final String? trailing;

  const _SectionLabel({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _DetailRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(label)),
      ],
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
