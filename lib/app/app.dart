import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/data/app_repository.dart';
import '../core/models/call_request.dart';
import '../core/models/user_profile.dart';
import '../core/services/call_request_service.dart';
import '../core/services/firebase_bootstrap.dart';
import '../core/services/navigation_service.dart';
import '../core/services/profile_service.dart';
import '../core/services/public_link_service.dart';
import '../features/auth/account_setup_page.dart';
import '../features/auth/auth_page.dart';
import '../features/auth/dudivo_intro_page.dart';
import '../features/community/community_feed_page.dart';
import '../features/community/community_topic_page.dart';
import '../features/call/voice_call_page.dart';
import '../features/home/home_page.dart';
import '../features/match/match_page.dart';
import '../features/messages/messages_page.dart';
import '../features/notifications/notifications_page.dart';
import '../features/profile/profile_page.dart';
import '../features/profile/profile_navigation.dart';
import 'theme/app_theme.dart';

class DUDIVOApp extends StatefulWidget {
  const DUDIVOApp({super.key});

  @override
  State<DUDIVOApp> createState() => _DUDIVOAppState();
}

class _DUDIVOAppState extends State<DUDIVOApp> {
  final repository = AppRepository.instance;

  static const MethodChannel _deepLinkChannel = MethodChannel(
    'com.dudivo.app/links',
  );
  String? _pendingDeepLink;

  _AppStage stage = _AppStage.starting;

  /// The destination selected during startup initialization.
  ///
  /// The DUDIVO intro animation is always shown first. Initialization decides
  /// where the user goes after the animation completes.
  _AppStage _startupDestination = _AppStage.login;

  String _pendingPhoneNumber = '';

  @override
  void initState() {
    super.initState();

    _deepLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final link = call.arguments?.toString();
        if (link != null && link.trim().isNotEmpty) {
          _pendingDeepLink = link.trim();
          _openPendingDeepLinkIfReady();
        }
      }
    });

    _loadInitialDeepLink();
    _initialize();
  }

  Future<void> _loadInitialDeepLink() async {
    try {
      final link = await _deepLinkChannel.invokeMethod<String>(
        'getInitialLink',
      );

      if (link != null && link.trim().isNotEmpty) {
        _pendingDeepLink = link.trim();
        _openPendingDeepLinkIfReady();
      }
    } catch (error) {
      debugPrint('DUDIVO deep link initialization failed -> $error');
    }
  }

  void _openPendingDeepLinkIfReady() {
    if (!mounted || stage != _AppStage.main || _pendingDeepLink == null) {
      return;
    }

    final link = _pendingDeepLink!;
    _pendingDeepLink = null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_handleDeepLink(link));
    });
  }

  Future<void> _handleDeepLink(String rawLink) async {
    final uri = Uri.tryParse(rawLink);
    if (uri == null) return;

    String type = '';
    String code = '';

    if (uri.scheme == 'dudivo') {
      type = uri.host.toLowerCase();
      code = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first.trim();
    } else if (uri.scheme == 'https' &&
        uri.host.toLowerCase() == 'dudivo.web.app') {
      if (uri.pathSegments.length >= 2) {
        type = uri.pathSegments.first.trim().toLowerCase();
        code = uri.pathSegments[1].trim();
      }
    } else {
      return;
    }

    if (code.isEmpty || !mounted) return;

    try {
      if (type == 'post') {
        final topic = await PublicLinkService.instance.resolvePost(code);

        if (!mounted) return;

        if (topic == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('That DUDIVO post is unavailable.')),
          );
          return;
        }

        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CommunityTopicPage(topic: topic)),
        );
        return;
      }

      if (type == 'profile') {
        final profile = await PublicLinkService.instance.resolveProfile(code);

        if (!mounted) return;

        if (profile == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('That DUDIVO profile is unavailable.'),
            ),
          );
          return;
        }

        await ProfileNavigation.openProfile(context, profile);
      }
    } catch (error) {
      debugPrint('DUDIVO shared link could not be opened -> $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open this DUDIVO link right now.'),
          ),
        );
      }
    }
  }

  Future<void> _initialize() async {
    try {
      debugPrint('DUDIVO App: FirebaseBootstrap.initialize starting');

      // Firebase MUST be initialized before FirebaseAuth is accessed.
      await FirebaseBootstrap.initialize().timeout(const Duration(seconds: 12));

      debugPrint('DUDIVO App: FirebaseBootstrap.initialize complete');

      if (!mounted) return;

      final user = FirebaseAuth.instance.currentUser;

      debugPrint('DUDIVO App: currentUser = ${user?.uid ?? 'null'}');

      if (user == null) {
        _startupDestination = _AppStage.login;

        if (!mounted) return;

        // Always show the DUDIVO startup animation.
        setState(() {
          stage = _AppStage.intro;
        });

        return;
      }

      debugPrint('DUDIVO App: loading profile for ${user.uid}');

      final profile = await ProfileService.instance
          .getProfile(user.uid)
          .timeout(const Duration(seconds: 10));

      debugPrint(
        'DUDIVO App: profile load complete -> '
        '${profile != null ? 'profile found' : 'profile missing'}',
      );

      if (!mounted) return;

      if (profile != null) {
        _startupDestination = _AppStage.main;
      } else {
        _pendingPhoneNumber = user.phoneNumber ?? '';
        _startupDestination = _AppStage.accountSetup;
      }

      // The intro is a startup experience, not first-time onboarding.
      // It appears on every fresh app launch.
      setState(() {
        stage = _AppStage.intro;
      });

      debugPrint(
        'DUDIVO App: startup destination -> '
        '${_startupDestination.name}',
      );
    } catch (error, stackTrace) {
      debugPrint('DUDIVO App: startup initialization failed -> $error');

      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      // Even if initialization fails, preserve the branded startup animation
      // and safely continue to authentication afterwards.
      _startupDestination = _AppStage.login;

      setState(() {
        stage = _AppStage.intro;
      });

      debugPrint('DUDIVO App: startup fallback -> intro -> login');
    }
  }

  void finishIntro() {
    if (!mounted) return;

    // Startup initialization already determined the destination while the
    // branded DUDIVO animation was being prepared.
    setState(() {
      stage = _startupDestination;
    });
  }

  void openAccountSetup(String phoneNumber) {
    if (!mounted) return;

    setState(() {
      _pendingPhoneNumber = phoneNumber;
      stage = _AppStage.accountSetup;
    });
  }

  Future<void> finishAuthentication(User user) async {
    if (!mounted) return;

    try {
      final profile = await ProfileService.instance.getProfile(user.uid);

      if (!mounted) return;

      setState(() {
        stage = profile != null ? _AppStage.main : _AppStage.accountSetup;
        if (profile == null) {
          _pendingPhoneNumber = user.phoneNumber ?? '';
        }
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not load your profile: $error')),
        );
    }
  }

  Future<void> finishAccountSetup({
    required String phoneNumber,
    required String name,
    required String username,
    required String bio,
    required int age,
    required String gender,
  }) async {
    await repository.logIn(
      phoneNumber: phoneNumber,
      name: name,
      username: username,
      bio: bio,
      age: age,
      gender: gender,
    );

    final userId = ProfileService.instance.currentUserId;

    if (userId != null) {
      final existing = await ProfileService.instance.getProfile(userId);

      final now = DateTime.now();

      final profile = existing == null
          ? UserProfile(
              id: userId,
              displayName: name,
              username: username.trim().isEmpty ? null : username.trim(),
              bio: bio.trim().isEmpty ? null : bio.trim(),
              age: age,
              gender: gender,
              online: true,
              availableForCalls: true,
              createdAt: now,
              updatedAt: now,
            )
          : existing.copyWith(
              displayName: name,
              username: username.trim().isEmpty ? null : username.trim(),
              bio: bio.trim().isEmpty ? null : bio.trim(),
              age: age,
              gender: gender,
              online: true,
              availableForCalls: true,
            );

      await ProfileService.instance.saveProfile(profile);
    }

    if (!mounted) return;

    setState(() {
      _pendingPhoneNumber = '';
      stage = _AppStage.main;
    });
    _openPendingDeepLinkIfReady();
  }

  Future<void> logout() async {
    await repository.logOut();

    if (!mounted) return;

    setState(() {
      _pendingPhoneNumber = '';
      stage = _AppStage.login;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: NavigationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      restorationScopeId: 'dudivo',
      title: 'DUDIVO',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: switch (stage) {
        _AppStage.starting => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        _AppStage.intro => DudivoIntroPage(onFinished: finishIntro),
        _AppStage.login => AuthPage(onAuthenticated: finishAuthentication),
        _AppStage.accountSetup => AccountSetupPage(
          phoneNumber: _pendingPhoneNumber,
          onComplete: finishAccountSetup,
        ),
        _AppStage.main => MainShell(onLogout: logout),
      },
    );
  }
}

enum _AppStage { starting, intro, login, accountSetup, main }

class MainShell extends StatefulWidget {
  final VoidCallback onLogout;

  const MainShell({super.key, required this.onLogout});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;

  StreamSubscription<List<CallRequest>>? _incomingCallSubscription;

  /// Pending requests currently visible from Firebase.
  ///
  /// MainShell owns global call alerts, while CallRequestsPage remains a
  /// separate live inbox/manual fallback.
  List<CallRequest> _incomingRequests = const <CallRequest>[];

  /// Requests already surfaced to the user during their current pending state.
  ///
  /// IDs are automatically released when Firebase reports that the request is
  /// no longer pending, preventing stale IDs from accumulating forever.
  final Set<String> _handledIncomingCallIds = <String>{};

  bool _incomingCallDialogVisible = false;
  bool _openingIncomingCall = false;

  @override
  void initState() {
    super.initState();
    _startIncomingCallListener();
  }

  void _startIncomingCallListener() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    _incomingCallSubscription = CallRequestService.instance
        .incomingRequests(user.uid)
        .listen(
          (requests) {
            _handleIncomingRequests(requests);
          },
          onError: (_) {
            // A temporary listener failure must not crash the main app shell.
          },
        );
  }

  void _handleIncomingRequests(List<CallRequest> requests) {
    if (!mounted) {
      return;
    }

    _incomingRequests = List<CallRequest>.from(requests);

    // Release IDs once Firebase confirms they are no longer pending.
    final activeIds = requests.map((request) => request.id).toSet();

    _handledIncomingCallIds.removeWhere(
      (requestId) => !activeIds.contains(requestId),
    );

    unawaited(_showNextIncomingCall());
  }

  Future<void> _showNextIncomingCall() async {
    if (!mounted || _incomingCallDialogVisible || _openingIncomingCall) {
      return;
    }

    CallRequest? nextRequest;

    for (final request in _incomingRequests) {
      if (_handledIncomingCallIds.contains(request.id)) {
        continue;
      }

      nextRequest = request;
      break;
    }

    if (nextRequest == null) {
      return;
    }

    _handledIncomingCallIds.add(nextRequest.id);

    await _showIncomingCallDialog(nextRequest);

    // If multiple requests arrived while a dialog was visible, surface the
    // next one after the previous request has been handled.
    if (mounted) {
      unawaited(_showNextIncomingCall());
    }
  }

  Future<void> _showIncomingCallDialog(CallRequest request) async {
    if (!mounted || _incomingCallDialogVisible || _openingIncomingCall) {
      return;
    }

    _incomingCallDialogVisible = true;

    try {
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return PopScope(
            canPop: false,
            child: AlertDialog(
              icon: const Icon(Icons.call_received_rounded, size: 42),
              title: const Text('Incoming voice call'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 30,
                    child: Text(
                      request.fromName.isEmpty
                          ? '?'
                          : request.fromName[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    request.fromName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Would like to start a voice conversation.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              actions: [
                TextButton.icon(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Decline'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Accept'),
                ),
              ],
            ),
          );
        },
      );

      if (!mounted) {
        return;
      }

      if (accepted == true) {
        await _acceptIncomingCall(request);
      } else {
        await _declineIncomingCall(request);
      }
    } finally {
      _incomingCallDialogVisible = false;
    }
  }

  Future<void> _acceptIncomingCall(CallRequest request) async {
    if (_openingIncomingCall || !mounted) {
      return;
    }

    _openingIncomingCall = true;

    try {
      // Re-read the request because the caller may have cancelled while the
      // incoming dialog was visible.
      final latest = await CallRequestService.instance.getRequest(request.id);

      if (latest == null ||
          latest.status != CallRequestStatus.pending ||
          latest.toUserId != AppRepository.currentUserId) {
        return;
      }

      final accepted = await CallRequestService.instance.accept(request.id);

      if (!accepted) {
        if (!mounted) {
          return;
        }

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'This call request was already handled or is no longer available.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );

        return;
      }

      if (!mounted) {
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceCallPage(
            callId: request.id,
            localUserId: AppRepository.currentUserId,
            remoteUserId: request.fromUserId,
            remoteName: request.fromName,
            outgoing: false,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Unable to accept the call: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      _openingIncomingCall = false;
    }
  }

  Future<void> _declineIncomingCall(CallRequest request) async {
    try {
      await CallRequestService.instance.decline(request.id);
    } catch (_) {
      // Best-effort decline. The request may already have been removed.
    } finally {
      _incomingRequests.removeWhere((item) => item.id == request.id);
    }
  }

  @override
  void dispose() {
    _incomingCallSubscription?.cancel();
    super.dispose();
  }

  void changePage(int value) {
    if (value == index) {
      return;
    }

    setState(() {
      index = value;
    });
  }

  void openNotifications() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsPage()));
  }

  void openCommunity() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CommunityFeedPage()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        onDiscover: () => changePage(2),
        onMessages: () => changePage(1),
        onNotifications: openNotifications,
        onCommunity: openCommunity,
      ),
      const MessagesPage(),
      const MatchPage(),
      const NotificationsPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: changePage,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chats',
          ),
          NavigationDestination(
            icon: Icon(Icons.call_outlined),
            selectedIcon: Icon(Icons.call_rounded),
            label: 'Calls',
          ),
          NavigationDestination(
            icon: Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt_rounded),
            label: 'Pulse',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
