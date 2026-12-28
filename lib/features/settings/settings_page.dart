import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import 'muted_posts_page.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/permission_service.dart';
import '../../core/services/privacy_service.dart';
import '../../core/services/public_link_service.dart';
import '../../core/services/settings_service.dart';
import '../../core/widgets/section_title.dart';
import '../premium/monetization_page.dart';
import '../premium/visitors_page.dart';
import '../profile/widgets/profile_studio_sheet.dart';
import 'widgets/settings_switch_tile.dart';
import 'widgets/settings_tile.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AppRepository repository = AppRepository.instance;

  bool _busy = false;
  bool _privacyLoaded = false;
  bool _privacySaving = false;
  bool _discoverable = false;

  @override
  void initState() {
    super.initState();
    _loadServerPrivacy();
  }

  Future<void> _loadServerPrivacy() async {
    try {
      final value = await PublicLinkService.instance
          .getCurrentProfileDiscoverability();

      await repository.updateProfileSettings(discoverable: value);

      if (!mounted) return;
      setState(() {
        _discoverable = value;
        _privacyLoaded = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _discoverable = false;
        _privacyLoaded = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not verify profile privacy. Discovery remains disabled: $error',
          ),
        ),
      );
    }
  }

  Future<void> _saveDiscoverability(bool value) async {
    if (!_privacyLoaded || _privacySaving) return;

    setState(() => _privacySaving = true);
    try {
      await PublicLinkService.instance.publishCurrentProfile(
        discoverable: value,
      );

      await repository.updateProfileSettings(discoverable: value);

      if (!mounted) return;
      setState(() => _discoverable = value);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update privacy setting: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _privacySaving = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await _confirm(
      title: 'Log out?',
      message: 'You can sign back in later.',
      confirmLabel: 'Log out',
    );

    if (!confirmed || !mounted) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await repository.logOut();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await _confirm(
      title: 'Delete account?',
      message:
          'This signs out the current Firebase account and clears the local DUDIVO session. This action cannot be undone from the app.',
      confirmLabel: 'Delete',
      destructive: true,
    );

    if (!confirmed || !mounted) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      try {
        await user?.delete();
      } on FirebaseAuthException catch (error) {
        if (!mounted) {
          return;
        }

        final message = error.code == 'requires-recent-login'
            ? 'For security, Firebase requires a recent sign-in before this account can be deleted.'
            : 'The account could not be deleted right now. Please try again.';

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));

        return;
      }

      await repository.logOut();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(
                        dialogContext,
                      ).colorScheme.error,
                    )
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  void _showMutedPosts() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const MutedPostsPage()));
  }

  void _showBlockedUsers() {
    final blocked = PrivacyService.blockedUsers;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: blocked.isEmpty
                ? const SizedBox(
                    height: 180,
                    child: Center(child: Text('You have no blocked users.')),
                  )
                : ListView(
                    shrinkWrap: true,
                    children: [
                      const ListTile(
                        title: Text(
                          'Blocked users',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      ...blocked.map(
                        (userId) => ListTile(
                          leading: const CircleAvatar(
                            child: Icon(Icons.person_off_outlined),
                          ),
                          title: Text(userId),
                          trailing: TextButton(
                            onPressed: () {
                              PrivacyService.unblock(userId);
                              Navigator.of(sheetContext).pop();
                              setState(() {});
                            },
                            child: const Text('Unblock'),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = repository.currentAccount;
    final settings = repository.profileSettings;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    (account?.name ?? 'U').trim().isEmpty
                        ? 'U'
                        : (account?.name ?? 'U').trim()[0].toUpperCase(),
                  ),
                ),
                title: Text(account?.name ?? 'DUDIVO User'),
                subtitle: Text(
                  account?.username != null && account!.username.isNotEmpty
                      ? '@${account.username}'
                      : 'Account settings',
                ),
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(title: 'Discovery & privacy'),

            Card(
              child: Column(
                children: [
                  SettingsSwitchTile(
                    title: 'Allow people to find me',
                    subtitle: !_privacyLoaded
                        ? 'Privacy setting unavailable. Discovery stays disabled.'
                        : _privacySaving
                        ? 'Saving privacy setting...'
                        : 'When off, your profile is hidden from discovery.',
                    value: _privacyLoaded && _discoverable,
                    onChanged: (value) {
                      if (!_privacyLoaded || _privacySaving) return;
                      _saveDiscoverability(value);
                    },
                  ),
                  SettingsSwitchTile(
                    title: 'Show online status',
                    subtitle: 'Let other users see when you are online.',
                    value: settings.showOnlineStatus,
                    onChanged: (value) async {
                      await repository.updateProfileSettings(
                        showOnlineStatus: value,
                      );
                      PrivacyService.showOnlineStatus = value;
                      if (mounted) {
                        setState(() {});
                      }
                    },
                  ),
                  SettingsSwitchTile(
                    title: 'Allow Fav Of',
                    subtitle: 'Allow other users to add you to Fav Of.',
                    value: settings.allowEcho,
                    onChanged: (value) async {
                      await repository.updateProfileSettings(allowEcho: value);
                      if (mounted) {
                        setState(() {});
                      }
                    },
                  ),
                  SettingsSwitchTile(
                    title: 'Show my badges',
                    subtitle: 'Allow others to see your earned badges.',
                    value: settings.showBadges,
                    onChanged: (value) async {
                      await repository.updateProfileSettings(showBadges: value);
                      if (mounted) {
                        setState(() {});
                      }
                    },
                  ),
                  SettingsSwitchTile(
                    title: 'Available for voice calls',
                    subtitle:
                        'Let people discover you for voice conversations.',
                    value: repository.currentProfile?.availableForCalls ?? true,
                    onChanged: (value) async {
                      final current = repository.currentProfile;
                      if (current == null) return;
                      await repository.saveProfile(
                        current.copyWith(availableForCalls: value),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  SettingsTile(
                    icon: Icons.person_rounded,
                    title: 'Profile Studio',
                    subtitle: 'Preview your profile photo, shape and backdrop',
                    onTap: () {
                      final current = repository.currentProfile;
                      if (current == null) return;
                      ProfileStudioSheet.show(
                        context,
                        current,
                        current.profileImagePath,
                        (path) {
                          if (path == null) return;
                          unawaited(
                            repository.saveProfile(
                              current.copyWith(
                                profileImagePath: path,
                                avatarUrl: path,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  SettingsTile(
                    icon: Icons.visibility_outlined,
                    title: 'Visitors',
                    subtitle: 'See who visited your profile',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            VisitorsPage(userId: AppRepository.currentUserId),
                      ),
                    ),
                  ),
                  SettingsTile(
                    icon: Icons.block_outlined,
                    title: 'Muted posts',
                    subtitle: repository.mutedCommunityTopics.isEmpty
                        ? 'No muted posts'
                        : '${repository.mutedCommunityTopics.length} muted',
                    onTap: _showMutedPosts,
                  ),
                  const SizedBox(height: 8),
                  SettingsTile(
                    icon: Icons.block_outlined,
                    title: 'Blocked users',
                    subtitle: PrivacyService.blockedUsers.isEmpty
                        ? 'No blocked users'
                        : '${PrivacyService.blockedUsers.length} blocked',
                    onTap: _showBlockedUsers,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(title: 'Notifications'),

            Card(
              child: Column(
                children: [
                  SettingsSwitchTile(
                    title: 'Notifications',
                    subtitle: 'Receive DUDIVO activity notifications.',
                    value: SettingsService.notifications,
                    onChanged: (value) {
                      SettingsService.notifications = value;
                      if (!value) {
                        NotificationService.clear();
                      }
                      setState(() {});
                    },
                  ),
                  SettingsSwitchTile(
                    title: 'Sounds',
                    subtitle: 'Play notification and interaction sounds.',
                    value: SettingsService.sound,
                    onChanged: (value) {
                      SettingsService.sound = value;
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(title: 'Voice & permissions'),

            Card(
              child: Column(
                children: [
                  SettingsTile(
                    icon: Icons.mic_none_rounded,
                    title: 'Microphone',
                    subtitle: PermissionService.supportsMicrophone
                        ? 'Required for voice calls and rooms'
                        : 'Not required on this platform',
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);

                      final granted =
                          await PermissionService.ensureMicrophonePermission();

                      if (!mounted) {
                        return;
                      }

                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            granted
                                ? 'Microphone is ready for voice features.'
                                : 'Microphone permission is not available.',
                          ),
                        ),
                      );
                    },
                  ),
                  SettingsTile(
                    icon: Icons.notifications_outlined,
                    title: 'Notification permission',
                    subtitle: 'Check notification availability',
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);

                      final granted =
                          await PermissionService.ensureNotificationPermission();

                      if (!mounted) {
                        return;
                      }

                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            granted
                                ? 'Notifications are ready.'
                                : 'Notification permission is not available.',
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(title: 'DUDIVO Plus'),

            Card(
              child: SettingsTile(
                icon: Icons.workspace_premium_rounded,
                title: 'Premium, coins & gifts',
                subtitle: 'Manage DUDIVO Plus and virtual features',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MonetizationPage()),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),
            const SectionTitle(title: 'Account'),

            Card(
              child: Column(
                children: [
                  SettingsTile(
                    icon: Icons.logout_rounded,
                    title: 'Log out',
                    subtitle: 'End the current DUDIVO session',
                    onTap: _logout,
                  ),
                  SettingsTile(
                    icon: Icons.delete_forever_outlined,
                    title: 'Delete account',
                    subtitle: 'Permanently remove the current Firebase account',
                    onTap: _deleteAccount,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Card(
              child: const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('About DUDIVO'),
                subtitle: Text('Meet people. Talk freely.'),
              ),
            ),

            if (_busy) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}
