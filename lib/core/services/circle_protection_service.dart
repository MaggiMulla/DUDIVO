import 'premium_access_service.dart';

enum CircleProtectionLevel {
  none,
  premium,
}

/// Premium Circle protection foundation.
///
/// This is intentionally authorization-focused. It does not bypass Circle
/// governance, moderation, bans, blocks, or safety restrictions.
class CircleProtectionService {
  CircleProtectionService._();

  static final CircleProtectionService instance =
      CircleProtectionService._();

  final PremiumAccessService _premium =
      PremiumAccessService.instance;

  final Map<String, CircleProtectionLevel> _levels =
      <String, CircleProtectionLevel>{};

  CircleProtectionLevel levelFor(String roomId) {
    return _levels[roomId] ?? CircleProtectionLevel.none;
  }

  bool setLevel({
    required String roomId,
    required String ownerId,
    required CircleProtectionLevel level,
  }) {
    if (level == CircleProtectionLevel.premium &&
        !_premium.hasPremium(ownerId)) {
      return false;
    }

    _levels[roomId] = level;

    return true;
  }

  bool requiresPremium(String roomId) {
    return levelFor(roomId) == CircleProtectionLevel.premium;
  }

  bool canEnter({
    required String roomId,
    required String userId,
  }) {
    if (!requiresPremium(roomId)) {
      return true;
    }

    return _premium.hasPremium(userId);
  }

  void clear(String roomId) {
    _levels.remove(roomId);
  }
}
