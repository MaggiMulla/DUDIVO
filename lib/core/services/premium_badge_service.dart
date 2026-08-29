class PremiumBadgeService {
  static bool _enabled = false;

  static bool get enabled => _enabled;

  static void enable() {
    _enabled = true;
  }

  static void disable() {
    _enabled = false;
  }
}
