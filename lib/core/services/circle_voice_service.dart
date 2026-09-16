import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/call_signal.dart';
import '../models/voice_room.dart';
import 'call_signaling_service.dart';
import 'safety_service.dart';
import 'voice_call_service.dart';

/// Coordinates live Circle audio using the existing DUDIVO WebRTC and
/// Firebase signaling stack.
///
/// Firebase carries signaling/control messages only.
/// Actual audio always travels through WebRTC.
class CircleVoiceService {
  CircleVoiceService({
    required this.roomId,
    required this.userId,
    CallSignalingService? signaling,
  }) : _signaling = signaling ?? CallSignalingService.instance;

  final String roomId;
  final String userId;
  final CallSignalingService _signaling;

  final Map<String, VoiceCallService> _peers = <String, VoiceCallService>{};

  final Map<String, bool> _remoteConnected = <String, bool>{};

  final Set<String> _handledCandidates = <String>{};

  bool _started = false;
  bool _ending = false;
  Future<void> _queue = Future<void>.value();

  void Function(String peerId, MediaStream stream)? onRemoteStream;
  void Function(String peerId, VoiceCallSessionState state)? onPeerStateChanged;

  bool get isStarted => _started;

  bool get hasLocalAudio {
    for (final peer in _peers.values) {
      if (peer.hasLocalAudio) {
        return true;
      }
    }
    return false;
  }

  String _callId(String peerId) {
    final a = userId.compareTo(peerId) < 0 ? userId : peerId;
    final b = userId.compareTo(peerId) < 0 ? peerId : userId;
    return 'circle:$roomId:$a:$b';
  }

  bool _isSpeaker(VoiceRoomParticipant participant) {
    switch (participant.role) {
      case VoiceRoomRole.owner:
      case VoiceRoomRole.admin:
      case VoiceRoomRole.callMod:
      case VoiceRoomRole.speaker:
        return true;
      case VoiceRoomRole.listener:
        return false;
    }
  }

  Future<void> start() async {
    if (_started || _ending) {
      return;
    }

    _started = true;
    _ending = false;

    _signaling.subscribe(userId, _handleSignal);
  }

  Future<void> synchronize(List<VoiceRoomParticipant> participants) async {
    if (!_started || _ending) {
      return;
    }

    final me = participants
        .where((participant) => participant.userId == userId)
        .cast<VoiceRoomParticipant?>()
        .firstOrNull;

    if (me == null) {
      await stop();
      return;
    }

    final desired = <String>{};

    if (_isSpeaker(me)) {
      for (final participant in participants) {
        if (participant.userId == userId) {
          continue;
        }

        if (_isSpeaker(participant)) {
          desired.add(participant.userId);
        }
      }
    } else {
      // A listener only establishes receive-only connections to active
      // speakers. Speakers initiate the offer where possible.
      for (final participant in participants) {
        if (participant.userId == userId) {
          continue;
        }

        if (_isSpeaker(participant)) {
          desired.add(participant.userId);
        }
      }
    }

    final stale = _peers.keys
        .where((peerId) => !desired.contains(peerId))
        .toList();

    for (final peerId in stale) {
      await _removePeer(peerId);
    }

    for (final peerId in desired) {
      await _ensurePeer(peerId, localIsSpeaker: _isSpeaker(me));
    }
  }

  Future<void> _ensurePeer(
    String peerId, {
    required bool localIsSpeaker,
  }) async {
    if (_ending || peerId == userId) {
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: userId,
      secondUserId: peerId,
    )) {
      return;
    }

    if (_peers.containsKey(peerId)) {
      return;
    }

    final voice = VoiceCallService();

    voice.onRemoteStream = (stream) {
      onRemoteStream?.call(peerId, stream);
    };

    voice.onConnectionStateChanged = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _remoteConnected[peerId] = true;
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _remoteConnected.remove(peerId);
      }

      onPeerStateChanged?.call(peerId, _mapConnectionState(state));
    };

    voice.onLocalIceCandidate = (candidate) {
      unawaited(_sendCandidate(peerId, candidate));
    };

    _peers[peerId] = voice;

    try {
      final shouldOffer = userId.compareTo(peerId) < 0;

      if (localIsSpeaker) {
        await voice.prepareLocalCall();
      } else {
        await voice.prepareReceiveOnlyCall();
      }

      if (localIsSpeaker && shouldOffer) {
        final offer = await voice.createOffer();

        await _signaling.send(
          CallSignal(
            callId: _callId(peerId),
            fromUserId: userId,
            toUserId: peerId,
            type: CallSignalType.offer,
            sdp: offer.sdp,
            createdAt: DateTime.now(),
          ),
        );
      }
    } catch (_) {
      await _removePeer(peerId);
    }
  }

  VoiceCallSessionState _mapConnectionState(RTCPeerConnectionState state) {
    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        return VoiceCallSessionState.connected;

      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        return VoiceCallSessionState.failed;

      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        return VoiceCallSessionState.ended;

      default:
        return VoiceCallSessionState.connecting;
    }
  }

  Future<void> _handleSignal(CallSignal signal) {
    _queue = _queue
        .catchError((_) {})
        .then<void>((_) => _processSignal(signal));

    return _queue;
  }

  Future<void> _processSignal(CallSignal signal) async {
    if (_ending) {
      return;
    }

    if (signal.toUserId != userId || signal.fromUserId == userId) {
      return;
    }

    if (!signal.callId.startsWith('circle:$roomId:')) {
      return;
    }

    final expectedCallId = _callId(signal.fromUserId);

    if (signal.callId != expectedCallId) {
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: userId,
      secondUserId: signal.fromUserId,
    )) {
      return;
    }

    switch (signal.type) {
      case CallSignalType.offer:
        await _handleOffer(signal);
        break;

      case CallSignalType.answer:
        await _handleAnswer(signal);
        break;

      case CallSignalType.iceCandidate:
        await _handleCandidate(signal);
        break;

      case CallSignalType.end:
        await _removePeer(signal.fromUserId);
        break;
    }
  }

  Future<void> _handleOffer(CallSignal signal) async {
    final peerId = signal.fromUserId;
    final sdp = signal.sdp;

    if (sdp == null || sdp.trim().isEmpty) {
      return;
    }

    var voice = _peers[peerId];

    if (voice == null) {
      voice = VoiceCallService();

      voice.onRemoteStream = (stream) {
        onRemoteStream?.call(peerId, stream);
      };

      voice.onConnectionStateChanged = (state) {
        onPeerStateChanged?.call(peerId, _mapConnectionState(state));
      };

      voice.onLocalIceCandidate = (candidate) {
        unawaited(_sendCandidate(peerId, candidate));
      };

      _peers[peerId] = voice;
    }

    await voice.prepareReceiveOnlyCall();

    final answer = await voice.acceptRemoteOffer(
      RTCSessionDescription(sdp, 'offer'),
      receiveOnly: true,
    );

    await _signaling.send(
      CallSignal(
        callId: _callId(peerId),
        fromUserId: userId,
        toUserId: peerId,
        type: CallSignalType.answer,
        sdp: answer.sdp,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _handleAnswer(CallSignal signal) async {
    final voice = _peers[signal.fromUserId];
    final sdp = signal.sdp;

    if (voice == null || sdp == null || sdp.trim().isEmpty) {
      return;
    }

    await voice.setRemoteAnswer(RTCSessionDescription(sdp, 'answer'));
  }

  Future<void> _handleCandidate(CallSignal signal) async {
    final candidate = signal.candidate;

    if (candidate == null || candidate.trim().isEmpty) {
      return;
    }

    final key = [
      signal.fromUserId,
      candidate,
      signal.sdpMid ?? '',
      signal.sdpMLineIndex?.toString() ?? '',
    ].join('|');

    if (!_handledCandidates.add(key)) {
      return;
    }

    var voice = _peers[signal.fromUserId];

    if (voice == null) {
      voice = VoiceCallService();
      _peers[signal.fromUserId] = voice;
    }

    await voice.addRemoteCandidate(
      RTCIceCandidate(candidate, signal.sdpMid, signal.sdpMLineIndex),
    );
  }

  Future<void> _sendCandidate(String peerId, RTCIceCandidate candidate) async {
    if (_ending) {
      return;
    }

    final candidateValue = candidate.candidate;

    if (candidateValue == null || candidateValue.trim().isEmpty) {
      return;
    }

    try {
      await _signaling.send(
        CallSignal(
          callId: _callId(peerId),
          fromUserId: userId,
          toUserId: peerId,
          type: CallSignalType.iceCandidate,
          candidate: candidateValue,
          sdpMid: candidate.sdpMid,
          sdpMLineIndex: candidate.sdpMLineIndex,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {}
  }

  Future<void> _removePeer(String peerId) async {
    final voice = _peers.remove(peerId);
    _remoteConnected.remove(peerId);

    if (voice == null) {
      return;
    }

    try {
      await voice.endCall();
    } catch (_) {}
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    for (final voice in _peers.values) {
      await voice.setMicrophoneMuted(muted);
    }
  }

  Future<void> stop() async {
    if (_ending && !_started) {
      return;
    }

    _ending = true;
    _started = false;

    _signaling.unsubscribe(userId, _handleSignal);

    final peers = Map<String, VoiceCallService>.from(_peers);
    _peers.clear();
    _remoteConnected.clear();
    _handledCandidates.clear();

    for (final entry in peers.entries) {
      try {
        await _signaling.send(
          CallSignal(
            callId: _callId(entry.key),
            fromUserId: userId,
            toUserId: entry.key,
            type: CallSignalType.end,
            createdAt: DateTime.now(),
          ),
        );
      } catch (_) {}

      try {
        await entry.value.endCall();
      } catch (_) {}
    }

    _ending = false;
  }

  Future<void> dispose() async {
    await stop();
  }
}

/// Kept local to this file so Circle voice state does not introduce a
/// dependency on the UI call page.
enum VoiceCallSessionState { idle, connecting, connected, ended, failed }
