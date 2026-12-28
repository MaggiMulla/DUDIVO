import 'dart:collection';

/// ===============================================================
/// DUDIVO PHASE 5 — BATCH 6
/// LIVE MODERATION & SAFETY RUNTIME
/// ===============================================================
///
/// Session-scoped safety state.
///
/// This runtime intentionally does not create permanent punishments.
/// Permanent blocking/report enforcement belongs to later safety layers.
///
/// Batch 6 responsibilities:
/// - Session removal / kick state.
/// - Temporary panel restrictions.
/// - Temporary speaking restrictions.
/// - Session cleanup.
/// - Moderator-safe permission checks.
/// ===============================================================

enum VoiceRoomSessionRestrictionType { none, panel, speaking, removed }

class VoiceRoomSessionSafetyState {
  const VoiceRoomSessionSafetyState({
    this.panelRestricted = false,
    this.speakingRestricted = false,
    this.removed = false,
    this.reason,
    this.updatedAt,
  });

  final bool panelRestricted;
  final bool speakingRestricted;
  final bool removed;
  final String? reason;
  final DateTime? updatedAt;

  bool get hasRestriction => panelRestricted || speakingRestricted || removed;

  VoiceRoomSessionSafetyState copyWith({
    bool? panelRestricted,
    bool? speakingRestricted,
    bool? removed,
    String? reason,
    bool clearReason = false,
    DateTime? updatedAt,
  }) {
    return VoiceRoomSessionSafetyState(
      panelRestricted: panelRestricted ?? this.panelRestricted,
      speakingRestricted: speakingRestricted ?? this.speakingRestricted,
      removed: removed ?? this.removed,
      reason: clearReason ? null : (reason ?? this.reason),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// In-memory session safety runtime.
///
/// Safety actions are scoped to the current Voice Room session.
/// Ending a Voice Room clears its runtime moderation state.
class VoiceRoomSafetyRuntime {
  VoiceRoomSafetyRuntime._();

  static final VoiceRoomSafetyRuntime instance = VoiceRoomSafetyRuntime._();

  final Map<String, Map<String, VoiceRoomSessionSafetyState>> _states = {};

  Map<String, VoiceRoomSessionSafetyState> _roomStates(String roomId) {
    return _states.putIfAbsent(
      roomId,
      () => <String, VoiceRoomSessionSafetyState>{},
    );
  }

  VoiceRoomSessionSafetyState stateFor({
    required String roomId,
    required String userId,
  }) {
    return _states[roomId]?[userId] ?? const VoiceRoomSessionSafetyState();
  }

  bool isRemoved({required String roomId, required String userId}) {
    return stateFor(roomId: roomId, userId: userId).removed;
  }

  bool isPanelRestricted({required String roomId, required String userId}) {
    final state = stateFor(roomId: roomId, userId: userId);

    return state.removed || state.panelRestricted;
  }

  bool isSpeakingRestricted({required String roomId, required String userId}) {
    final state = stateFor(roomId: roomId, userId: userId);

    return state.removed || state.speakingRestricted;
  }

  bool canJoin({required String roomId, required String userId}) {
    return !isRemoved(roomId: roomId, userId: userId);
  }

  bool canRequestPanel({required String roomId, required String userId}) {
    return !isPanelRestricted(roomId: roomId, userId: userId);
  }

  /// Marks a user as removed from the current live Voice Room session.
  ///
  /// This is session-scoped only. It does not alter permanent Voice Room
  /// membership, friendship, account state, or persistent governance data.
  void removeFromSession({
    required String roomId,
    required String userId,
    String? reason,
  }) {
    final current = stateFor(roomId: roomId, userId: userId);

    _storeOrClear(
      roomId: roomId,
      userId: userId,
      state: current.copyWith(
        removed: true,
        panelRestricted: true,
        speakingRestricted: true,
        reason: reason ?? current.reason,
        updatedAt: DateTime.now(),
      ),
    );
  }

  bool canSpeak({required String roomId, required String userId}) {
    return !isSpeakingRestricted(roomId: roomId, userId: userId);
  }

  void restrictPanel({
    required String roomId,
    required String userId,
    String? reason,
  }) {
    final states = _roomStates(roomId);
    final current = states[userId] ?? const VoiceRoomSessionSafetyState();

    states[userId] = current.copyWith(
      panelRestricted: true,
      reason: reason,
      updatedAt: DateTime.now(),
    );
  }

  void restorePanel({required String roomId, required String userId}) {
    final states = _states[roomId];

    if (states == null) {
      return;
    }

    final current = states[userId];

    if (current == null) {
      return;
    }

    final updated = current.copyWith(
      panelRestricted: false,
      clearReason: !current.speakingRestricted && !current.removed,
      updatedAt: DateTime.now(),
    );

    _storeOrClear(roomId: roomId, userId: userId, state: updated);
  }

  void restrictSpeaking({
    required String roomId,
    required String userId,
    String? reason,
  }) {
    final states = _roomStates(roomId);
    final current = states[userId] ?? const VoiceRoomSessionSafetyState();

    states[userId] = current.copyWith(
      speakingRestricted: true,
      reason: reason,
      updatedAt: DateTime.now(),
    );
  }

  void restoreSpeaking({required String roomId, required String userId}) {
    final states = _states[roomId];

    if (states == null) {
      return;
    }

    final current = states[userId];

    if (current == null) {
      return;
    }

    final updated = current.copyWith(
      speakingRestricted: false,
      clearReason: !current.panelRestricted && !current.removed,
      updatedAt: DateTime.now(),
    );

    _storeOrClear(roomId: roomId, userId: userId, state: updated);
  }

  void restoreToSession({required String roomId, required String userId}) {
    final states = _states[roomId];

    if (states == null) {
      return;
    }

    states.remove(userId);

    if (states.isEmpty) {
      _states.remove(roomId);
    }
  }

  void clearUser({required String roomId, required String userId}) {
    restoreToSession(roomId: roomId, userId: userId);
  }

  void endSession({required String roomId}) {
    _states.remove(roomId);
  }

  void clearAll() {
    _states.clear();
  }

  UnmodifiableMapView<String, VoiceRoomSessionSafetyState> statesForRoom(
    String roomId,
  ) {
    return UnmodifiableMapView(
      Map<String, VoiceRoomSessionSafetyState>.from(
        _states[roomId] ?? const <String, VoiceRoomSessionSafetyState>{},
      ),
    );
  }

  void _storeOrClear({
    required String roomId,
    required String userId,
    required VoiceRoomSessionSafetyState state,
  }) {
    if (!state.hasRestriction) {
      final states = _states[roomId];

      if (states == null) {
        return;
      }

      states.remove(userId);

      if (states.isEmpty) {
        _states.remove(roomId);
      }

      return;
    }

    _roomStates(roomId)[userId] = state;
  }
}
