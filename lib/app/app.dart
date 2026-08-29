import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/data/app_repository.dart';
import '../core/models/user_profile.dart';
import '../core/services/firebase_bootstrap.dart';
import '../core/services/navigation_service.dart';
import '../core/services/profile_service.dart';
import '../features/auth/account_setup_page.dart';
import '../features/auth/auth_page.dart';
import '../features/auth/dudivo_intro_page.dart';
import '../features/community/community_feed_page.dart';
import '../features/home/home_page.dart';
import '../features/match/match_page.dart';
import '../features/messages/messages_page.dart';
import '../features/notifications/notifications_page.dart';
import '../features/profile/profile_page.dart';
import '../features/rooms/voice_rooms_page.dart';
import 'theme/app_theme.dart';

class DUDIVOApp extends StatefulWidget {
  const DUDIVOApp({super.key});

  @override
  State<DUDIVOApp> createState() => _DUDIVOAppState();
}

class _DUDIVOAppState extends State<DUDIVOApp> {
  final repository = AppRepository.instance;

  _AppStage stage = _AppStage.starting;
  String _pendingPhoneNumber = '';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      debugPrint('DUDIVO App: FirebaseBootstrap.initialize starting');

      // Firebase MUST be completely initialized before any Firebase API
      // such as FirebaseAuth.instance is accessed.
      await FirebaseBootstrap.initialize().timeout(
        const Duration(seconds: 12),
      );

      debugPrint('DUDIVO App: FirebaseBootstrap.initialize complete');

      if (!mounted) return;

      final user = FirebaseAuth.instance.currentUser;

      debugPrint(
        'DUDIVO App: currentUser = ${user?.uid ?? 'null'}',
      );

      if (user == null) {
        debugPrint('DUDIVO App: no authenticated user -> intro');

        if (!mounted) return;

        setState(() {
          stage = _AppStage.intro;
        });
        return;
      }

      debugPrint(
        'DUDIVO App: loading profile for ${user.uid}',
      );

      final profile =
          await ProfileService.instance.getProfile(user.uid).timeout(
        const Duration(seconds: 10),
      );

      debugPrint(
        'DUDIVO App: profile load complete -> '
        '${profile != null ? 'profile found' : 'profile missing'}',
      );

      if (!mounted) return;

      setState(() {
        if (profile != null) {
          stage = _AppStage.main;
        } else {
          _pendingPhoneNumber = user.phoneNumber ?? '';
          stage = _AppStage.accountSetup;
        }
      });

      debugPrint(
        'DUDIVO App: startup stage -> ${stage.name}',
      );
    } catch (error, stackTrace) {
      debugPrint(
        'DUDIVO App: startup initialization failed -> $error',
      );
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        stage = _AppStage.login;
      });

      debugPrint('DUDIVO App: startup fallback -> login');
    }
  }

  void finishIntro() {
    if (!mounted) return;

    setState(() {
      stage = repository.isLoggedIn
          ? _AppStage.main
          : _AppStage.login;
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
        stage = profile != null
            ? _AppStage.main
            : _AppStage.accountSetup;
        if (profile == null) {
          _pendingPhoneNumber = user.phoneNumber ?? '';
        }
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not load your profile: $error'),
          ),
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
              username: username.trim().isEmpty
                  ? null
                  : username.trim(),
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
              username: username.trim().isEmpty
                  ? null
                  : username.trim(),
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
            body: Center(
              child: CircularProgressIndicator(),
            ),
          ),
        _AppStage.intro => DudivoIntroPage(
            onFinished: finishIntro,
          ),
        _AppStage.login => AuthPage(
            onAuthenticated: finishAuthentication,
          ),
        _AppStage.accountSetup => AccountSetupPage(
            phoneNumber: _pendingPhoneNumber,
            onComplete: finishAccountSetup,
          ),
        _AppStage.main => MainShell(
            onLogout: logout,
          ),
      },
    );
  }
}

enum _AppStage {
  starting,
  intro,
  login,
  accountSetup,
  main,
}

class MainShell extends StatefulWidget {
  final VoidCallback onLogout;

  const MainShell({
    super.key,
    required this.onLogout,
  });

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;

  void changePage(int value) {
    if (value == index) {
      return;
    }

    setState(() {
      index = value;
    });
  }

  void openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const NotificationsPage(),
      ),
    );
  }

  void openCommunity() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CommunityFeedPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomePage(
        onDiscover: () => changePage(1),
        onMessages: () => changePage(3),
        onNotifications: openNotifications,
        onCommunity: openCommunity,
      ),
      const VoiceRoomsPage(),
      const MatchPage(),
      const MessagesPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: index,
        children: pages,
      ),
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
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups_rounded),
            label: 'Circles',
          ),
          NavigationDestination(
            icon: Icon(Icons.graphic_eq_outlined),
            selectedIcon: Icon(Icons.graphic_eq_rounded),
            label: 'Talk',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Messages',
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
