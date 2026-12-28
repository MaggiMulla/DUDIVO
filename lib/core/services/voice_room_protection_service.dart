import 'premium_access_service.dart';

enum VoiceRoomProtectionLevel { none, premium }

/// Premium Voice Room protection foundation.
///
/// This is intentionally authorization-focused. It does not bypass Voice Room
/// governance, moderation, bans, blocks, or safety restrictions.
class VoiceRoomProtectionService {
  VoiceRoomProtectionService._();

  static final VoiceRoomProtectionService instance =
      VoiceRoomProtectionService._();

  final PremiumAccessService _premium = PremiumAccessService.instance;

  final Map<String, VoiceRoomProtectionLevel> _levels =
      <String, VoiceRoomProtectionLevel>{};

  VoiceRoomProtectionLevel levelFor(String roomId) {
    return _levels[roomId] ?? VoiceRoomProtectionLevel.none;
  }

  bool setLevel({
    required String roomId,
    required String ownerId,
    required VoiceRoomProtectionLevel level,
  }) {
    if (level == VoiceRoomProtectionLevel.premium &&
        !_premium.hasPremium(ownerId)) {
      return false;
    }

    _levels[roomId] = level;

    return true;
  }

  bool requiresPremium(String roomId) {
    return levelFor(roomId) == VoiceRoomProtectionLevel.premium;
  }

  bool canEnter({required String roomId, required String userId}) {
    if (!requiresPremium(roomId)) {
      return true;
    }

    return _premium.hasPremium(userId);
  }

  void clear(String roomId) {
    _levels.remove(roomId);
  }
}
