import 'package:flutter/material.dart';

class AccountSetupPage extends StatefulWidget {
  final String phoneNumber;

  final Future<void> Function({
    required String phoneNumber,
    required String name,
    required String username,
    required String bio,
    required int age,
    required String gender,
  }) onComplete;

  const AccountSetupPage({
    super.key,
    required this.phoneNumber,
    required this.onComplete,
  });

  @override
  State<AccountSetupPage> createState() => _AccountSetupPageState();
}

class _AccountSetupPageState extends State<AccountSetupPage> {
  final name = TextEditingController();
  final username = TextEditingController();
  final bio = TextEditingController();

  String? gender;
  int? age;
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    username.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    FocusScope.of(context).unfocus();

    final trimmedName = name.text.trim();
    final trimmedUsername = username.text.trim();
    final trimmedBio = bio.text.trim();

    if (trimmedName.length < 2) {
      _message('Enter a nickname with at least 2 characters.');
      return;
    }

    if (gender == null || gender!.isEmpty) {
      _message('Please select your gender.');
      return;
    }

    if (age == null) {
      _message('Please select your age.');
      return;
    }

    if (saving) return;

    setState(() {
      saving = true;
    });

    try {
      // Username is intentionally optional here.
      // DUDIVO-account users can provide their username during
      // the DUDIVO account authentication flow.
      await widget.onComplete(
        phoneNumber: widget.phoneNumber,
        name: trimmedName,
        username: trimmedUsername,
        bio: trimmedBio,
        age: age!,
        gender: gender!,
      );
    } catch (error) {
      if (mounted) {
        _message('Could not finish your profile: $error');
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Almost there'),
        centerTitle: true,
      ),
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 52,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          colors: [
                            scheme.primaryContainer,
                            scheme.secondaryContainer,
                          ],
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 42,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Create your DUDIVO profile',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Just a few details and you are ready to talk, discover and meet people.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 28),

                    Text(
                      'Nickname',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),

                    TextField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        hintText: 'What should people call you?',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 18),

                    Text(
                      'Gender',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),

                    DropdownButtonFormField<String>(
                      initialValue: gender,
                      decoration: const InputDecoration(
                        hintText: 'Select your gender',
                        prefixIcon: Icon(Icons.wc_rounded),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Male',
                          child: Text('Male'),
                        ),
                        DropdownMenuItem(
                          value: 'Female',
                          child: Text('Female'),
                        ),
                        DropdownMenuItem(
                          value: 'Non-binary',
                          child: Text('Non-binary'),
                        ),
                        DropdownMenuItem(
                          value: 'Prefer not to say',
                          child: Text('Prefer not to say'),
                        ),
                      ],
                      onChanged: saving
                          ? null
                          : (value) {
                              setState(() {
                                gender = value;
                              });
                            },
                    ),

                    const SizedBox(height: 18),

                    Text(
                      'Age',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),

                    DropdownButtonFormField<int>(
                      initialValue: age,
                      decoration: const InputDecoration(
                        hintText: 'Select your age',
                        prefixIcon: Icon(Icons.cake_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(
                        83,
                        (index) {
                          final value = index + 18;
                          return DropdownMenuItem<int>(
                            value: value,
                            child: Text('$value'),
                          );
                        },
                      ),
                      onChanged: saving
                          ? null
                          : (value) {
                              setState(() {
                                age = value;
                              });
                            },
                    ),

                    const SizedBox(height: 18),

                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('DUDIVO username'),
                      subtitle: const Text(
                        'Optional for now. Needed when connecting a DUDIVO account.',
                      ),
                      children: [
                        TextField(
                          controller: username,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'Choose a username',
                            prefixIcon: Icon(Icons.alternate_email_rounded),
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    TextField(
                      controller: bio,
                      maxLines: 3,
                      minLines: 2,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        labelText: 'Bio',
                        hintText: 'Tell people a little about yourself',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 28),

                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: saving ? null : finish,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: saving
                              ? const SizedBox(
                                  height: 21,
                                  width: 21,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Enter DUDIVO'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
