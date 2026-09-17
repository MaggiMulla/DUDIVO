import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/services/app_initializer.dart';
import 'core/services/app_error_service.dart';
import 'core/services/firebase_bootstrap.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);

    AppErrorService.set(
      details.exceptionAsString(),
    );
  };

  // Start the UI immediately.
  //
  // Firebase/session initialization must never prevent the Flutter
  // application from reaching runApp().
  runApp(const DUDIVOApp());

  

  // Continue startup work in the background.
  unawaited(
    runZonedGuarded(
      () async {
        await _initializeDUDIVO();
      },
      (Object error, StackTrace stack) {
        AppErrorService.set(error.toString());

        if (kDebugMode) {
          debugPrint('DUDIVO uncaught startup error: $error');
          debugPrintStack(stackTrace: stack);
        }
      },
    ),
  );
}

Future<void> _initializeDUDIVO() async {
  try {
    await FirebaseBootstrap.initialize().timeout(
      const Duration(seconds: 12),
    );

    await AppInitializer.initialize();
  } catch (error, stack) {
    AppErrorService.set(error.toString());

    if (kDebugMode) {
      debugPrint('DUDIVO startup initialization failed: $error');
      debugPrintStack(stackTrace: stack);
    }
  }
}
