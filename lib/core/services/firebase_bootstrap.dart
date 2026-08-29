import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class FirebaseBootstrap {
  FirebaseBootstrap._();

  static Future<void>? _initialization;

  static Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  static Future<void> _initialize() async {
    try {
      // Android FirebaseInitProvider may already have created the
      // default Firebase app before Flutter starts.
      //
      // Calling Firebase.initializeApp() in that situation produces
      // [core/duplicate-app]. That state is already valid, so treat
      // duplicate-app as successful initialization.

      try {
        Firebase.app();
        return;
      } on FirebaseException catch (e) {
        if (e.code != 'no-app') {
          rethrow;
        }
      }

      try {
        await Firebase.initializeApp();
      } on FirebaseException catch (e) {
        if (e.code != 'duplicate-app') {
          rethrow;
        }
      }

      // Final verification.
      Firebase.app();
    } catch (e, stackTrace) {
      debugPrint('DUDIVO Firebase bootstrap failed: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }
}
