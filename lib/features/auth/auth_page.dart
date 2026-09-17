import 'dart:math' as math;
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../core/services/auth_service.dart';
import 'login_page.dart';

class AuthPage extends StatefulWidget {
  final Future<void> Function(User user)? onAuthenticated;

  const AuthPage({
    super.key,
    this.onAuthenticated,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage>
    with SingleTickerProviderStateMixin {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  late final AnimationController _backgroundController;

  bool register = false;
  bool loading = false;
  bool obscurePassword = true;

  @override
  void initState() {
    super.initState();

    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _backgroundController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _authenticated(User user) async {
    if (!mounted) return;
    await widget.onAuthenticated?.call(user);
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      showMessage('Enter your email and password.');
      return;
    }

    if (password.length < 6) {
      showMessage('Password must contain at least 6 characters.');
      return;
    }

    if (loading) return;

    setState(() {
      loading = true;
    });

    try {
      late final UserCredential credential;

      if (register) {
        credential = await AuthService.instance.registerWithEmail(
          email: email,
          password: password,
        );
      } else {
        credential = await AuthService.instance.signInWithEmail(
          email: email,
          password: password,
        );
      }

      final user = credential.user;

      if (user != null) {
        await _authenticated(user);
      }
    } on FirebaseAuthException catch (error) {
      showMessage(_firebaseMessage(error));
    } catch (error) {
      showMessage('Something went wrong: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> signInWithGoogle() async {
    if (loading) return;

    setState(() {
      loading = true;
    });

    try {
      final credential =
          await AuthService.instance.signInWithGoogle();

      final user = credential.user;

      if (user != null) {
        await _authenticated(user);
      }
    } on FirebaseAuthException catch (error) {
      showMessage(_firebaseMessage(error));
    } catch (error) {
      showMessage('Google Sign-In failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> signInWithApple() async {
    if (loading) return;

    setState(() {
      loading = true;
    });

    try {
      final credential =
          await AuthService.instance.signInWithApple();

      final user = credential.user;

      if (user != null) {
        await _authenticated(user);
      }
    } on FirebaseAuthException catch (error) {
      showMessage(_firebaseMessage(error));
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) {
        showMessage('Apple Sign-In was cancelled.');
      } else {
        showMessage(
          'Apple Sign-In failed: ${error.message}',
        );
      }
    } catch (error) {
      showMessage('Apple Sign-In failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> openPhoneLogin() async {
    if (loading) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoginPage(
          onAuthenticated: (user) async {
            if (!mounted) return;
            Navigator.of(context).pop();
            await _authenticated(user);
          },
        ),
      ),
    );
  }

  Future<void> resetPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      showMessage('Enter your email first.');
      return;
    }

    try {
      await AuthService.instance.sendPasswordReset(email);
      showMessage('Password reset email sent.');
    } on FirebaseAuthException catch (error) {
      showMessage(_firebaseMessage(error));
    }
  }

  String _firebaseMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-not-found':
        return 'No DUDIVO account was found for that email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account already exists with that email.';
      case 'weak-password':
        return 'Choose a stronger password.';
      case 'network-request-failed':
        return 'Network connection failed. Try again.';
      default:
        return error.message ?? 'Authentication failed.';
    }
  }

  void showMessage(String message) {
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
      backgroundColor: scheme.surface,
      resizeToAvoidBottomInset: true,
      body: AnimatedBuilder(
        animation: _backgroundController,
        builder: (context, child) {
          final value = _backgroundController.value;

          return Stack(
            children: [
              _AuthBackground(
                progress: value,
                scheme: scheme,
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      24,
                      20,
                      32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: 470,
                      ),
                      child: _authContent(
                        theme: theme,
                        scheme: scheme,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _authContent({
    required ThemeData theme,
    required ColorScheme scheme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),

        // --------------------------------------------------------
        // BRAND
        // --------------------------------------------------------
        Column(
          children: [
            Hero(
              tag: 'dudivo-auth-logo',
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primary,
                      scheme.secondary,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(
                        alpha: 0.30,
                      ),
                      blurRadius: 30,
                      spreadRadius: 3,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: Colors.white,
                  size: 44,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'DUDIVO',
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 2.5,
                height: 1,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              'Where conversations become connections.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface.withValues(
                  alpha: 0.72,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 30),

        // --------------------------------------------------------
        // GLASS AUTH CARD
        // --------------------------------------------------------
        ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 18,
              sigmaY: 18,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                22,
                25,
                22,
                22,
              ),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(
                  alpha: 0.78,
                ),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(
                    alpha: 0.42,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: 35,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(
                      milliseconds: 250,
                    ),
                    child: Column(
                      key: ValueKey(register),
                      crossAxisAlignment:
                          CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          register
                              ? 'Create your account'
                              : 'Welcome back',
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          register
                              ? 'Start your DUDIVO journey in a few simple steps.'
                              : 'Your conversations are waiting for you.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface.withValues(
                              alpha: 0.68,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  _ModernTextField(
                    controller: emailController,
                    keyboardType:
                        TextInputType.emailAddress,
                    textInputAction:
                        TextInputAction.next,
                    label: 'Email address',
                    icon: Icons.mail_outline_rounded,
                  ),

                  const SizedBox(height: 14),

                  _ModernTextField(
                    controller: passwordController,
                    obscureText: obscurePassword,
                    textInputAction:
                        TextInputAction.done,
                    onSubmitted: (_) {
                      if (!loading) submit();
                    },
                    label: 'Password',
                    icon: Icons.lock_outline_rounded,
                    suffix: IconButton(
                      onPressed: loading
                          ? null
                          : () {
                              setState(() {
                                obscurePassword =
                                    !obscurePassword;
                              });
                            },
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),

                  if (!register) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed:
                            loading ? null : resetPassword,
                        child: const Text(
                          'Forgot password?',
                        ),
                      ),
                    ),
                  ] else
                    const SizedBox(height: 14),

                  const SizedBox(height: 8),

                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: loading ? null : submit,
                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(18),
                        ),
                      ),
                      child: loading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.center,
                              children: [
                                Text(
                                  register
                                      ? 'Create account'
                                      : 'Continue',
                                  style: const TextStyle(
                                    fontWeight:
                                        FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 19,
                                ),
                              ],
                            ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  Row(
                    children: [
                      Expanded(
                        child: Divider(
                          color: scheme.outlineVariant,
                        ),
                      ),
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(
                          horizontal: 14,
                        ),
                        child: Text(
                          'OR CONTINUE WITH',
                          style: theme.textTheme.labelSmall
                              ?.copyWith(
                            letterSpacing: 1.1,
                            color: scheme.onSurface.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Divider(
                          color: scheme.outlineVariant,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  _SocialButton(
                    onPressed:
                        loading ? null : signInWithGoogle,
                    icon:
                        Icons.account_circle_outlined,
                    label: 'Continue with Google',
                  ),

                  const SizedBox(height: 10),

                  _SocialButton(
                    onPressed:
                        loading ? null : signInWithApple,
                    icon: Icons.apple,
                    label: 'Continue with Apple',
                  ),

                  const SizedBox(height: 10),

                  _SocialButton(
                    onPressed:
                        loading ? null : openPhoneLogin,
                    icon: Icons.phone_outlined,
                    label: 'Continue with phone',
                  ),

                  const SizedBox(height: 18),

                  Container(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(
                        alpha: 0.42,
                      ),
                      borderRadius:
                          BorderRadius.circular(18),
                    ),
                    child: TextButton(
                      onPressed: loading
                          ? null
                          : () {
                              setState(() {
                                register = !register;
                              });
                            },
                      style: TextButton.styleFrom(
                        padding:
                            const EdgeInsets.symmetric(
                          vertical: 13,
                          horizontal: 16,
                        ),
                      ),
                      child: Text(
                        register
                            ? 'Already have an account? Sign in'
                            : 'New to DUDIVO? Create an account',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 18),

        Text(
          'By continuing, you agree to use DUDIVO respectfully and follow our community safety standards.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurface.withValues(
              alpha: 0.52,
            ),
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _AuthBackground extends StatelessWidget {
  final double progress;
  final ColorScheme scheme;

  const _AuthBackground({
    required this.progress,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    final firstX =
        math.sin(progress * math.pi * 2) * 55;

    final secondY =
        math.cos(progress * math.pi * 2) * 45;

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
                      0.42,
                    )!,
                    Color.lerp(
                      scheme.surface,
                      scheme.secondaryContainer,
                      0.55,
                    )!,
                  ],
                ),
              ),
            ),

            Positioned(
              top: -size.width * 0.25,
              left: -size.width * 0.15 + firstX,
              child: _GlowOrb(
                size: size.width * 0.72,
                color: scheme.primary,
                opacity: 0.15,
              ),
            ),

            Positioned(
              bottom: -size.width * 0.25 + secondY,
              right: -size.width * 0.18,
              child: _GlowOrb(
                size: size.width * 0.68,
                color: scheme.secondary,
                opacity: 0.15,
              ),
            ),

            Positioned(
              top: size.height * 0.40,
              right: -60 - firstX,
              child: _GlowOrb(
                size: 190,
                color: scheme.tertiary,
                opacity: 0.09,
              ),
            ),

            Positioned.fill(
              child: CustomPaint(
                painter: _BackgroundLinePainter(
                  color: scheme.primary.withValues(
                    alpha: 0.035,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;

  const _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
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
          color: color.withValues(alpha: opacity),
        ),
      ),
    );
  }
}

class _BackgroundLinePainter extends CustomPainter {
  final Color color;

  const _BackgroundLinePainter({
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    const spacing = 42.0;

    for (double x = -size.height; x < size.width; x += spacing) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(
    covariant _BackgroundLinePainter oldDelegate,
  ) {
    return oldDelegate.color != color;
  }
}

class _ModernTextField extends StatelessWidget {
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final ValueChanged<String>? onSubmitted;
  final String label;
  final IconData icon;
  final Widget? suffix;

  const _ModernTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.onSubmitted,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        filled: true,
        fillColor: scheme.surface.withValues(
          alpha: 0.70,
        ),
        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(
            color: scheme.outlineVariant,
          ),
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

class _SocialButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final IconData icon;
  final String label;

  const _SocialButton({
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          side: BorderSide(
            color: scheme.outlineVariant.withValues(
              alpha: 0.80,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}
