import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onContinue;
  final Future<void> Function(User user)? onAuthenticated;

  const LoginPage({
    super.key,
    this.onContinue,
    this.onAuthenticated,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final phoneController = TextEditingController();
  final otpController = TextEditingController();

  bool loading = false;
  bool usePhone = false;

  String? _verificationId;
  int? _resendToken;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    phoneController.dispose();
    otpController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Future<void> _submitEmailLogin() async {
    if (loading) return;

    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('Enter your email and password.');
      return;
    }

    setState(() {
      loading = true;
    });

    try {
      final credential = await AuthService.instance.signInWithEmail(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user != null) {
        await _finishLogin(user);
      }
    } on FirebaseAuthException catch (error) {
      _showMessage(_firebaseMessage(error));
    } catch (error) {
      _showMessage('Sign in failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> _startPhoneVerification({
    bool resend = false,
  }) async {
    if (loading) return;

    final phone = phoneController.text.trim();

    if (phone.isEmpty) {
      _showMessage('Enter your phone number.');
      return;
    }

    setState(() {
      loading = true;
    });

    try {
      await AuthService.instance.verifyPhoneNumber(
        phoneNumber: phone,
        forceResendingToken: resend ? _resendToken : null,
        onCodeSent: (verificationId, resendToken) {
          if (!mounted) return;

          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
          });

          _showOtpDialog();
        },
        onVerificationFailed: (error) {
          _showMessage(_firebaseMessage(error));
        },
        onVerificationCompleted: (credential) async {
          try {
            final result =
                await AuthService.instance.signInWithPhoneCredential(
              credential,
            );

            final user = result.user;

            if (user != null) {
              await _finishLogin(user);
            }
          } catch (error) {
            _showMessage('Phone sign in failed: $error');
          }
        },
        onCodeAutoRetrievalTimeout: (verificationId) {
          _verificationId = verificationId;
        },
      );
    } on FirebaseAuthException catch (error) {
      _showMessage(_firebaseMessage(error));
    } catch (error) {
      _showMessage('Phone verification failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    final verificationId = _verificationId;

    if (verificationId == null || verificationId.isEmpty) {
      _showMessage('Please request a verification code first.');
      return;
    }

    final smsCode = otpController.text.trim();

    if (smsCode.length < 4) {
      _showMessage('Enter the verification code.');
      return;
    }

    setState(() {
      loading = true;
    });

    try {
      final credential = AuthService.instance.phoneCredential(
        verificationId: verificationId,
        smsCode: smsCode,
      );

      final result =
          await AuthService.instance.signInWithPhoneCredential(
        credential,
      );

      final user = result.user;

      if (user != null) {


        await _finishLogin(user);
      }
    } on FirebaseAuthException catch (error) {
      _showMessage(_firebaseMessage(error));
    } catch (error) {
      _showMessage('Verification failed: $error');
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  void _showOtpDialog() {
    otpController.clear();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Enter verification code'),
          content: TextField(
            controller: otpController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(
              labelText: 'Verification code',
              prefixIcon: Icon(Icons.sms_outlined),
            ),
          ),
          actions: [
            TextButton(
              onPressed: loading
                  ? null
                  : () {
                      Navigator.of(context).pop();
                    },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: loading ? null : _verifyOtp,
              child: const Text('Verify'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _finishLogin(User user) async {
    if (!mounted) return;

    if (widget.onAuthenticated != null) {
      await widget.onAuthenticated!(user);
    }
  }

  String _firebaseMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account was found with these details.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'The email or password is incorrect.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'invalid-phone-number':
        return 'Please enter a valid phone number.';
      case 'invalid-verification-code':
        return 'The verification code is incorrect.';
      case 'session-expired':
        return 'The verification code has expired. Please request a new one.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled yet.';
      default:
        return error.message ?? 'Authentication failed.';
    }
  }

  Future<void> _forgotPassword() async {
    final email = emailController.text.trim();

    if (email.isEmpty) {
      _showMessage('Enter your email address first.');
      return;
    }

    try {
      await AuthService.instance.sendPasswordReset(email);
      _showMessage('Password reset email sent.');
    } on FirebaseAuthException catch (error) {
      _showMessage(_firebaseMessage(error));
    } catch (error) {
      _showMessage('Could not send password reset email: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      gradient: LinearGradient(
                        colors: [
                          scheme.primaryContainer,
                          scheme.secondaryContainer,
                        ],
                      ),
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 38,
                          backgroundColor: scheme.surface,
                          child: Icon(
                            Icons.graphic_eq_rounded,
                            size: 40,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'DUDIVO',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Meet people. Talk. Discover.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        icon: Icon(Icons.email_outlined),
                        label: Text('Email'),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.phone_outlined),
                        label: Text('Phone'),
                      ),
                    ],
                    selected: <bool>{usePhone},
                    onSelectionChanged: loading
                        ? null
                        : (selection) {
                            setState(() {
                              usePhone = selection.first;
                            });
                          },
                  ),

                  const SizedBox(height: 20),

                  if (usePhone) ...[
                    TextField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        hintText: '+91 9876543210',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: loading ? null : _startPhoneVerification,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Send verification code'),
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: loading ? null : _forgotPassword,
                        child: const Text('Forgot password?'),
                      ),
                    ),

                    const SizedBox(height: 8),

                    FilledButton(
                      onPressed: loading ? null : _submitEmailLogin,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        child: loading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Sign in'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
