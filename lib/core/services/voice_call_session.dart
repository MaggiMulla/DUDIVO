import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/call_signal.dart';
import 'call_signaling_service.dart';
import 'voice_call_service.dart';

enum VoiceCallSessionState {
  idle,
  connecting,
  connected,
  ended,
  failed,
}

/// Coordinates WebRTC and signaling for one voice call.
class VoiceCallSession {
  VoiceCallSession({
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
    CallSignalingService? signaling,
    VoiceCallService? voice,
  })  : _signaling =
            signaling ?? CallSignalingService.instance,
        _voice =
            voice ?? VoiceCallService();

  final String callId;
  final String localUserId;
  final String remoteUserId;

  final CallSignalingService _signaling;
  final VoiceCallService _voice;

  VoiceCallSessionState _state =
      VoiceCallSessionState.idle;

  void Function(VoiceCallSessionState state)?
      onStateChanged;

  VoiceCallSessionState get state =>
      _state;

  VoiceCallService get voice =>
      _voice;

  bool _subscribed = false;
  bool _ending = false;
  bool _endSignalSent = false;
  final List<CallSignal> _pendingIceCandidates = <CallSignal>[];

  void _setState(
    VoiceCallSessionState value,
  ) {
    _state = value;
    onStateChanged?.call(value);
  }

  void _subscribe() {
    if (_subscribed) {
      return;
    }

    _signaling.subscribe(
      localUserId,
      _handleSignal,
    );

    _subscribed = true;
  }

  void _unsubscribe() {
    if (!_subscribed) {
      return;
    }

    _signaling.unsubscribe(
      localUserId,
      _handleSignal,
    );

    _subscribed = false;
  }

  Future<void> startOutgoingCall() async {
    if (_state != VoiceCallSessionState.idle) {
      return;
    }

    try {
      _setState(
        VoiceCallSessionState.connecting,
      );

      _subscribe();
    _voice.onConnectionStateChanged = _handleConnectionState;

      _voice.onLocalIceCandidate =
          (candidate) {
        _sendIceCandidate(candidate);
      };

      await _voice.prepareLocalCall();

      final offer =
          await _voice.createOffer();

      await _signaling.send(
        CallSignal(
          callId: callId,
          fromUserId: localUserId,
          toUserId: remoteUserId,
          type: CallSignalType.offer,
          sdp: offer.sdp,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      _setState(
        VoiceCallSessionState.failed,
      );
    }
  }

  Future<void> startIncomingCall() async {
    if (_state != VoiceCallSessionState.idle) {
      return;
    }

    try {
      _setState(VoiceCallSessionState.connecting);

      _subscribe();
    _voice.onConnectionStateChanged = _handleConnectionState;

      _voice.onLocalIceCandidate = (candidate) {
        _sendIceCandidate(candidate);
      };

      // The caller's offer may already be waiting in the
      // in-memory signaling transport. Consume only signals
      // belonging to this call.
      final pending = _signaling.takePendingSignals(
        localUserId,
        callId: callId,
        where: (signal) =>
            signal.fromUserId == remoteUserId &&
            signal.toUserId == localUserId &&
            signal.type == CallSignalType.offer,
      );

      for (final signal in pending) {
        await _handleSignal(signal);
      }
    } catch (_) {
      _setState(VoiceCallSessionState.failed);
    }
  }

  void _handleConnectionState(
    RTCPeerConnectionState state,
  ) {
    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _setState(VoiceCallSessionState.connected);
        break;

      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _setState(VoiceCallSessionState.failed);
        break;

      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        if (_state != VoiceCallSessionState.ended) {
          _setState(VoiceCallSessionState.ended);
        }
        break;

      default:
        break;
    }
  }

  Future<void> _handleSignal(
    CallSignal signal,
  ) async {
    if (signal.callId != callId ||
        signal.fromUserId != remoteUserId ||
        signal.toUserId != localUserId) {
      return;
    }

    try {
      switch (signal.type) {
        case CallSignalType.offer:
          await _handleOffer(signal);
          break;

        case CallSignalType.answer:
          await _handleAnswer(signal);
          break;

        case CallSignalType.iceCandidate:
          await _handleIceCandidate(signal);
          break;

        case CallSignalType.end:
          await endCall(sendSignal: false);
          break;
      }
    } catch (_) {
      _setState(
        VoiceCallSessionState.failed,
      );
    }
  }

  Future<void> _handleOffer(
    CallSignal signal,
  ) async {
    final sdp = signal.sdp;

    if (sdp == null || sdp.isEmpty) {
      return;
    }

    _voice.onLocalIceCandidate =
        (candidate) {
      _sendIceCandidate(candidate);
    };

    await _voice.prepareLocalCall();
    await _flushPendingIceCandidates();

    final answer =
        await _voice.acceptRemoteOffer(
      RTCSessionDescription(
        sdp,
        'offer',
      ),
    );

    await _signaling.send(
      CallSignal(
        callId: callId,
        fromUserId: localUserId,
        toUserId: remoteUserId,
        type: CallSignalType.answer,
        sdp: answer.sdp,
        createdAt: DateTime.now(),
      ),
    );

  }

  Future<void> _handleAnswer(
    CallSignal signal,
  ) async {
    final sdp = signal.sdp;

    if (sdp == null || sdp.isEmpty) {
      return;
    }

    await _voice.setRemoteAnswer(
      RTCSessionDescription(
        sdp,
        'answer',
      ),
    );

    await _flushPendingIceCandidates();

  }

  Future<void> _handleIceCandidate(
    CallSignal signal,
  ) async {
    final candidate = signal.candidate;

    if (candidate == null ||
        candidate.isEmpty) {
      return;
    }

    if (!_voice.hasPeerConnection) {
      _pendingIceCandidates.add(signal);
      return;
    }

    await _voice.addRemoteCandidate(
      RTCIceCandidate(
        candidate,
        signal.sdpMid,
        signal.sdpMLineIndex,
      ),
    );
  }

  Future<void> _flushPendingIceCandidates() async {
    if (!_voice.hasPeerConnection ||
        _pendingIceCandidates.isEmpty) {
      return;
    }

    final pending = List<CallSignal>.from(_pendingIceCandidates);
    _pendingIceCandidates.clear();

    for (final signal in pending) {
      final candidate = signal.candidate;

      if (candidate == null || candidate.isEmpty) {
        continue;
      }

      await _voice.addRemoteCandidate(
        RTCIceCandidate(
          candidate,
          signal.sdpMid,
          signal.sdpMLineIndex,
        ),
      );
    }
  }

  Future<void> _sendIceCandidate(
    RTCIceCandidate candidate,
  ) async {
    await _signaling.send(
      CallSignal(
        callId: callId,
        fromUserId: localUserId,
        toUserId: remoteUserId,
        type: CallSignalType.iceCandidate,
        candidate: candidate.candidate,
        sdpMid: candidate.sdpMid,
        sdpMLineIndex: candidate.sdpMLineIndex,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> endCall({
    bool sendSignal = true,
  }) async {
    if (_ending || _state == VoiceCallSessionState.ended) {
      return;
    }

    _ending = true;

    try {
      if (sendSignal && !_endSignalSent) {
        _endSignalSent = true;

        await _signaling.send(
          CallSignal(
            callId: callId,
            fromUserId: localUserId,
            toUserId: remoteUserId,
            type: CallSignalType.end,
            createdAt: DateTime.now(),
          ),
        );
      }

      _unsubscribe();
      _pendingIceCandidates.clear();

      await _voice.endCall();
      await _signaling.clearCall(localUserId, callId);

      _setState(
        VoiceCallSessionState.ended,
      );
    } finally {
      _ending = false;
    }
  }

  Future<void> dispose() async {
    if (_state != VoiceCallSessionState.ended) {
      await endCall(sendSignal: false);
      return;
    }

    _unsubscribe();
    _pendingIceCandidates.clear();
    await _voice.dispose();
  }
}
