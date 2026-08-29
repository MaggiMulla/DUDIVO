import 'package:flutter/material.dart';

import '../../core/models/user_profile.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/profile_service.dart';

class ProfilePage extends StatefulWidget {
  final bool editable;

  const ProfilePage({
    super.key,
    this.editable = true,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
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
  bool availableForCalls = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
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
      final user = AuthService.instance.currentUser;

      if (user == null) {
        return;
      }

      final loaded =
          await ProfileService.instance.ensureProfile(
        displayName: user.displayName,
      );

      if (!mounted) return;

      profile = loaded;
      nameController.text = loaded.displayName;
      usernameController.text =
          loaded.username ?? '';
      bioController.text = loaded.bio ?? '';
      locationController.text =
          loaded.location ?? '';
      ageController.text =
          loaded.age?.toString() ?? '';
      languagesController.text =
          loaded.languages.join(', ');
      interestsController.text =
          loaded.interests.join(', ');
      availableForCalls =
          loaded.availableForCalls;
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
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

    if (current == null) return;

    final name = nameController.text.trim();

    if (name.isEmpty) {
      showMessage('Display name cannot be empty.');
      return;
    }

    int? age;

    if (ageController.text.trim().isNotEmpty) {
      age = int.tryParse(
        ageController.text.trim(),
      );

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
        username:
            usernameController.text.trim().isEmpty
                ? null
                : usernameController.text.trim(),
        bio:
            bioController.text.trim().isEmpty
                ? null
                : bioController.text.trim(),
        location:
            locationController.text.trim().isEmpty
                ? null
                : locationController.text.trim(),
        age: age,
        languages:
            parseList(languagesController.text),
        interests:
            parseList(interestsController.text),
        availableForCalls:
            availableForCalls,
      );

      await ProfileService.instance.saveProfile(
        updated,
      );

      if (!mounted) return;

      setState(() {
        profile = updated;
      });

      showMessage('Profile saved.');
    } catch (error) {
      showMessage(
        'Could not save profile: $error',
      );
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  Future<void> signOut() async {
    await ProfileService.instance.setOnline(
      profile?.id ??
          AuthService.instance.currentUser?.uid ??
          '',
      false,
    );

    await AuthService.instance.signOut();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My profile'),
        actions: [
          if (widget.editable)
            IconButton(
              tooltip: 'Sign out',
              onPressed: signOut,
              icon: const Icon(
                Icons.logout_rounded,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: CircleAvatar(
              radius: 48,
              backgroundColor:
                  scheme.primaryContainer,
              child: Text(
                nameController.text.isEmpty
                    ? '?'
                    : nameController.text[0]
                        .toUpperCase(),
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              'Your DUDIVO identity',
              style: theme.textTheme.titleMedium
                  ?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: nameController,
            enabled: widget.editable,
            decoration: const InputDecoration(
              labelText: 'Display name',
              prefixIcon:
                  Icon(Icons.person_outline),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: usernameController,
            enabled: widget.editable,
            decoration: const InputDecoration(
              labelText: 'Username',
              prefixIcon:
                  Icon(Icons.alternate_email),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ageController,
            enabled: widget.editable,
            keyboardType:
                TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Age',
              prefixIcon:
                  Icon(Icons.cake_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: locationController,
            enabled: widget.editable,
            decoration: const InputDecoration(
              labelText: 'Location',
              prefixIcon:
                  Icon(Icons.location_on_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: bioController,
            enabled: widget.editable,
            maxLines: 4,
            maxLength: 160,
            decoration: const InputDecoration(
              labelText: 'Bio',
              alignLabelWithHint: true,
              prefixIcon:
                  Icon(Icons.edit_note_rounded),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: languagesController,
            enabled: widget.editable,
            decoration: const InputDecoration(
              labelText:
                  'Languages',
              hintText:
                  'English, Hindi, Bengali',
              prefixIcon:
                  Icon(Icons.translate_rounded),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: interestsController,
            enabled: widget.editable,
            decoration: const InputDecoration(
              labelText:
                  'Interests',
              hintText:
                  'Music, gaming, travel',
              prefixIcon:
                  Icon(Icons.interests_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Available for voice calls',
              style: TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text(
              'Allow DUDIVO matching to show you '
              'when you are available.',
            ),
            value: availableForCalls,
            onChanged: widget.editable
                ? (value) {
                    setState(() {
                      availableForCalls =
                          value;
                    });
                  }
                : null,
          ),
          const SizedBox(height: 20),
          if (widget.editable)
            FilledButton.icon(
              onPressed:
                  saving ? null : save,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child:
                          CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(
                      Icons.save_rounded,
                    ),
              label: Text(
                saving
                    ? 'Saving...'
                    : 'Save profile',
              ),
            ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding:
                  const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Profile status',
                    style: TextStyle(
                      fontWeight:
                          FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    profile?.premium == true
                        ? 'Premium member'
                        : 'Standard member',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${profile?.badges.length ?? 0} badges',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${profile?.rating ?? 0} rating',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
