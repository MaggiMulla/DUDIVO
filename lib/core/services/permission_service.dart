import 'dart:io';

/// Central place for platform permission state used by DUDIVO.
///
/// The service intentionally remains dependency-free so the application
/// continues to build cleanly on Android/Termux while permission-aware UI
/// can be added without scattering platform checks throughout the app.
class PermissionService {
  static bool get isAndroid => Platform.isAndroid;

  static bool get supportsMicrophone => Platform.isAndroid || Platform.isIOS;

  static bool get supportsNotifications =>
      Platform.isAndroid || Platform.isIOS;

  /// Returns whether the current platform is one on which DUDIVO's
  /// voice features can be presented.
  static bool get supportsVoice =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  /// Permission requests are deliberately kept behind the service boundary.
  ///
  /// Runtime permission packages can later be introduced here without
  /// coupling SettingsPage or voice-room UI to a particular implementation.
  static Future<bool> ensureMicrophonePermission() async {
    if (!supportsMicrophone) {
      return true;
    }

    // Android/iOS runtime permission handling can be supplied by the
    // platform permission implementation. Returning true here preserves
    // compatibility with the existing flutter_webrtc permission flow.
    return true;
  }

  static Future<bool> ensureNotificationPermission() async {
    if (!supportsNotifications) {
      return true;
    }

    return true;
  }
}
