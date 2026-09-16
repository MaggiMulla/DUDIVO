import 'package:flutter/foundation.dart';

import '../data/app_repository.dart';
import 'storage_service.dart';
import 'block_service.dart';
import 'friend_request_service.dart';
import 'friend_service.dart';
import 'notification_service.dart';
import 'pulse_service.dart';
import 'presence_service.dart';
import 'privacy_service.dart';
import 'session_service.dart';
import 'circle_batch5_runtime.dart';
import 'coin_service.dart';

class AppInitializer {
  static const Duration _timeout = Duration(seconds: 10);

  static Future<void> initialize() async {
    // Batch 5: remove expired moderation context and stale session data.
    await CircleBatch5Runtime.instance.runMaintenance();
    // These are local/essential startup operations.
    await _run(
      'StorageService.initialize',
      () => StorageService.instance.initialize(),
    );

    await _run(
      'SessionService.synchronize',
      () => SessionService.synchronize(),
    );

    // Everything below can depend on Firebase/network state.
    // Never make the initial UI wait for these operations.
    _runBackground(
      'SessionService.registerDeviceSession',
      () => SessionService.registerDeviceSession(),
    );

    _runBackground(
      'CoinService.initializeCurrentUser',
      () => CoinService.initializeCurrentUser(),
    );

    _runBackground(
      'BlockService.initializeCurrentUser',
      () => BlockService.initializeCurrentUser(),
    );

    _runBackground(
      'PrivacyService.initializeCurrentUser',
      () => PrivacyService.initializeCurrentUser(),
    );

    _runBackground(
      'FriendService.initializeCurrentUser',
      () => FriendService.initializeCurrentUser(),
    );

    _runBackground(
      'FriendRequestService.initializeCurrentUser',
      () => FriendRequestService.initializeCurrentUser(),
    );

    _runBackground(
      'NotificationService.initializeCurrentUser',
      () => NotificationService.initializeCurrentUser(),
    );

    _runBackground('PulseService.start', () => PulseService.instance.start());

    _runBackground(
      'PresenceService.setCurrentUserOnline',
      () => PresenceService.setCurrentUserOnline(),
    );

    _runBackground(
      'AppRepository.initialize',
      () => AppRepository.instance.initialize(),
    );

    _runBackground(
      'AppRepository.createDefaultDudiePosts',
      () => AppRepository.instance.createDefaultDudiePosts(),
    );
  }

  static Future<void> _run(
    String name,
    Future<void> Function() operation,
  ) async {
    try {
      if (kDebugMode) {
        debugPrint('DUDIVO startup: $name');
      }

      await operation().timeout(_timeout);

      if (kDebugMode) {
        debugPrint('DUDIVO startup complete: $name');
      }
    } catch (error, stack) {
      if (kDebugMode) {
        debugPrint('DUDIVO startup failed/skipped: $name -> $error');
        debugPrintStack(stackTrace: stack);
      }
    }
  }

  static void _runBackground(String name, Future<void> Function() operation) {
    Future<void>(() async {
      await _run(name, operation);
    });
  }
}
