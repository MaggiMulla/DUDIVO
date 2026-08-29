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

class _AuthPageState extends State<AuthPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool register = false;
  bool loading = false;
  bool obscurePassword = true;

  @override
  void dispose() {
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
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primaryContainer,
              scheme.surface,
              scheme.secondaryContainer,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 28, 22, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 460,
                ),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [
                          BoxShadow(
                            blurRadius: 30,
                            spreadRadius: 1,
                            color:
                                scheme.shadow.withValues(alpha: 0.10),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 76,
                            width: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  scheme.primary,
                                  scheme.secondary,
                                ],
                              ),
                            ),
                            child: const Icon(
                              Icons.graphic_eq_rounded,
                              size: 40,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'DUDIVO',
                            style: theme.textTheme.headlineMedium
                                ?.copyWith(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Talk freely. Meet naturally.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Real conversations with people around you.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      register
                          ? 'Create your DUDIVO'
                          : 'Welcome back',
                      style:
                          theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      register
                          ? 'Create an account and choose your profile details later.'
                          : 'Sign in and continue your conversations.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: emailController,
                      keyboardType:
                          TextInputType.emailAddress,
                      textInputAction:
                          TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon:
                            Icon(Icons.mail_outline_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 13),
                    TextField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      textInputAction:
                          TextInputAction.done,
                      onSubmitted: (_) {
                        if (!loading) submit();
                      },
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon:
                            const Icon(Icons.lock_outline_rounded),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () {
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
                    ),
                    if (!register) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed:
                              loading ? null : resetPassword,
                          child:
                              const Text('Forgot password?'),
                        ),
                      ),
                    ] else
                      const SizedBox(height: 10),
                    FilledButton(
                      onPressed: loading ? null : submit,
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(vertical: 14),
                        child: loading
                            ? const SizedBox(
                                height: 21,
                                width: 21,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                register
                                    ? 'Create account'
                                    : 'Sign in',
                              ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Expanded(child: Divider()),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR',
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed:
                          loading ? null : signInWithGoogle,
                      icon: const Icon(
                        Icons.account_circle_outlined,
                      ),
                      label:
                          const Text('Continue with Google'),
                    ),
                    const SizedBox(height: 9),
                    OutlinedButton.icon(
                      onPressed:
                          loading ? null : signInWithApple,
                      icon: const Icon(Icons.apple),
                      label:
                          const Text('Continue with Apple'),
                    ),
                    const SizedBox(height: 9),
                    OutlinedButton.icon(
                      onPressed:
                          loading ? null : openPhoneLogin,
                      icon: const Icon(
                        Icons.phone_outlined,
                      ),
                      label:
                          const Text('Continue with phone'),
                    ),
                    const SizedBox(height: 18),
                    TextButton(
                      onPressed: loading
                          ? null
                          : () {
                              setState(() {
                                register = !register;
                              });
                            },
                      child: Text(
                        register
                            ? 'Already have an account? Sign in'
                            : 'New to DUDIVO? Create an account',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'You can choose your nickname, gender and age after signing in.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
