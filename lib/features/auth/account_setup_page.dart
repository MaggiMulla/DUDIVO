import 'dart:ui';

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
  State<AccountSetupPage> createState() =>
      _AccountSetupPageState();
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
      _message(
        'Enter a nickname with at least 2 characters.',
      );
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
        _message(
          'Could not finish your profile: $error',
        );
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
        SnackBar(
          content: Text(message),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          _SetupBackground(
            scheme: scheme,
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior
                            .onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      18,
                      20,
                      32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 470,
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.stretch,
                        children: [
                          _TopBar(
                            onBack: saving
                                ? null
                                : () {
                                    Navigator.of(context).pop();
                                  },
                          ),

                          const SizedBox(height: 22),

                          _SetupHeader(
                            theme: theme,
                            scheme: scheme,
                          ),

                          const SizedBox(height: 28),

                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(30),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(
                                sigmaX: 18,
                                sigmaY: 18,
                              ),
                              child: Container(
                                padding:
                                    const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: scheme.surface.withValues(
                                    alpha: 0.80,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(30),
                                  border: Border.all(
                                    color: scheme.outlineVariant
                                        .withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black
                                          .withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 30,
                                      offset:
                                          const Offset(0, 14),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .stretch,
                                  children: [
                                    _SectionTitle(
                                      title:
                                          'Tell us about yourself',
                                      subtitle:
                                          'This helps make your DUDIVO profile feel personal.',
                                    ),

                                    const SizedBox(height: 22),

                                    _ModernField(
                                      controller: name,
                                      label: 'Nickname',
                                      hintText:
                                          'What should people call you?',
                                      icon:
                                          Icons.person_outline_rounded,
                                      textCapitalization:
                                          TextCapitalization.words,
                                    ),

                                    const SizedBox(height: 14),

                                    _ModernField(
                                      controller: username,
                                      label:
                                          'Username (optional)',
                                      hintText:
                                          '@yourname',
                                      icon:
                                          Icons.alternate_email_rounded,
                                    ),

                                    const SizedBox(height: 14),

                                    _ModernField(
                                      controller: bio,
                                      label: 'About you (optional)',
                                      hintText:
                                          'Tell people something about yourself...',
                                      icon:
                                          Icons.auto_awesome_outlined,
                                      maxLines: 3,
                                      textCapitalization:
                                          TextCapitalization.sentences,
                                    ),

                                    const SizedBox(height: 26),

                                    _SectionTitle(
                                      title: 'A little more',
                                      subtitle:
                                          'Used to personalize your experience.',
                                    ),

                                    const SizedBox(height: 18),

                                    Text(
                                      'Gender',
                                      style: theme
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                        fontWeight:
                                            FontWeight.w700,
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: [
                                        _ChoiceChip(
                                          label: 'Male',
                                          icon:
                                              Icons.male_rounded,
                                          selected:
                                              gender == 'Male',
                                          onSelected: saving
                                              ? null
                                              : () {
                                                  setState(() {
                                                    gender =
                                                        'Male';
                                                  });
                                                },
                                        ),
                                        _ChoiceChip(
                                          label: 'Female',
                                          icon:
                                              Icons.female_rounded,
                                          selected:
                                              gender == 'Female',
                                          onSelected: saving
                                              ? null
                                              : () {
                                                  setState(() {
                                                    gender =
                                                        'Female';
                                                  });
                                                },
                                        ),
                                        _ChoiceChip(
                                          label: 'Other',
                                          icon: Icons
                                              .person_outline_rounded,
                                          selected:
                                              gender == 'Other',
                                          onSelected: saving
                                              ? null
                                              : () {
                                                  setState(() {
                                                    gender =
                                                        'Other';
                                                  });
                                                },
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 22),

                                    Text(
                                      'Age',
                                      style: theme
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                        fontWeight:
                                            FontWeight.w700,
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    _AgeSelector(
                                      selectedAge: age,
                                      enabled: !saving,
                                      onChanged: (value) {
                                        setState(() {
                                          age = value;
                                        });
                                      },
                                    ),

                                    const SizedBox(height: 28),

                                    SizedBox(
                                      height: 54,
                                      child: FilledButton(
                                        onPressed:
                                            saving ? null : finish,
                                        style:
                                            FilledButton.styleFrom(
                                          shape:
                                              RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                        ),
                                        child: saving
                                            ? const SizedBox(
                                                height: 22,
                                                width: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.2,
                                                  color:
                                                      Colors.white,
                                                ),
                                              )
                                            : Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .center,
                                                children: [
                                                  const Text(
                                                    'Enter DUDIVO',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight
                                                              .w700,
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                    width: 8,
                                                  ),
                                                  const Icon(
                                                    Icons
                                                        .arrow_forward_rounded,
                                                    size: 19,
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),

                                    const SizedBox(height: 14),

                                    Text(
                                      'You can update your profile later from Profile & Settings.',
                                      textAlign:
                                          TextAlign.center,
                                      style: theme
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                        color: scheme.onSurface
                                            .withValues(
                                          alpha: 0.55,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupBackground extends StatelessWidget {
  final ColorScheme scheme;

  const _SetupBackground({
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox.expand(
        child: Stack(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.surface,
                    Color.lerp(
                      scheme.surface,
                      scheme.primaryContainer,
                      0.50,
                    )!,
                    Color.lerp(
                      scheme.surface,
                      scheme.secondaryContainer,
                      0.48,
                    )!,
                  ],
                ),
              ),
            ),
            Positioned(
              top: -110,
              right: -100,
              child: _BlurCircle(
                size: 280,
                color: scheme.primary,
              ),
            ),
            Positioned(
              bottom: -140,
              left: -100,
              child: _BlurCircle(
                size: 320,
                color: scheme.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlurCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _BlurCircle({
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: 45,
        sigmaY: 45,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.14),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback? onBack;

  const _TopBar({
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onBack,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surface
                    .withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
              ),
            ),
          ),
        ),
        const Spacer(),
        Text(
          'DUDIVO',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        const Spacer(),
        const SizedBox(width: 48),
      ],
    );
  }
}

class _SetupHeader extends StatelessWidget {
  final ThemeData theme;
  final ColorScheme scheme;

  const _SetupHeader({
    required this.theme,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 86,
          height: 86,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                scheme.primary,
                scheme.secondary,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(
                  alpha: 0.28,
                ),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 40,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Let’s make it yours',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Create a profile that feels like you.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurface.withValues(
              alpha: 0.68,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurface.withValues(
              alpha: 0.62,
            ),
          ),
        ),
      ],
    );
  }
}

class _ModernField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData icon;
  final int maxLines;
  final TextCapitalization textCapitalization;

  const _ModernField({
    required this.controller,
    required this.label,
    required this.hintText,
    required this.icon,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextField(
      controller: controller,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        alignLabelWithHint: maxLines > 1,
        prefixIcon: Padding(
          padding: EdgeInsets.only(
            bottom: maxLines > 1 ? 45 : 0,
          ),
          child: Icon(icon),
        ),
        filled: true,
        fillColor: scheme.surface.withValues(
          alpha: 0.72,
        ),
        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: 0.72,
            ),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.primary,
            width: 1.8,
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onSelected;

  const _ChoiceChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChoiceChip(
      selected: selected,
      onSelected:
          onSelected == null ? null : (_) => onSelected!(),
      avatar: Icon(
        icon,
        size: 18,
        color: selected
            ? scheme.onPrimaryContainer
            : scheme.onSurfaceVariant,
      ),
      label: Text(label),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      side: BorderSide(
        color: selected
            ? scheme.primary.withValues(alpha: 0.5)
            : scheme.outlineVariant.withValues(
                alpha: 0.65,
              ),
      ),
      selectedColor: scheme.primaryContainer,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 9,
      ),
    );
  }
}

class _AgeSelector extends StatelessWidget {
  final int? selectedAge;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const _AgeSelector({
    required this.selectedAge,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: selectedAge,
      decoration: InputDecoration(
        prefixIcon: const Icon(
          Icons.cake_outlined,
        ),
        labelText: 'Select your age',
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      items: List.generate(
        83,
        (index) {
          final value = index + 18;

          return DropdownMenuItem<int>(
            value: value,
            child: Text('$value years old'),
          );
        },
      ),
      onChanged: enabled
          ? (value) {
              if (value != null) {
                onChanged(value);
              }
            }
          : null,
    );
  }
}
