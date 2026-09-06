import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../models/call_signal.dart';
import 'call_signaling_service.dart';
import 'voice_call_service.dart';
import 'safety_service.dart';

enum VoiceCallSessionState { idle, connecting, connected, ended, failed }

/// Coordinates WebRTC and signaling for one voice call.
class VoiceCallSession {
  VoiceCallSession({
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
    CallSignalingService? signaling,
    VoiceCallService? voice,
  }) : _signaling = signaling ?? CallSignalingService.instance,
       _voice = voice ?? VoiceCallService();

  final String callId;
  final String localUserId;
  final String remoteUserId;

  final CallSignalingService _signaling;
  final VoiceCallService _voice;

  VoiceCallSessionState _state = VoiceCallSessionState.idle;

  void Function(VoiceCallSessionState state)? onStateChanged;

  VoiceCallSessionState get state => _state;

  VoiceCallService get voice => _voice;

  bool _subscribed = false;
  bool _ending = false;
  bool _endSignalSent = false;
  bool _outgoingStarted = false;
  bool _incomingStarted = false;
  bool _offerHandled = false;
  bool _answerHandled = false;

  Timer? _connectionTimeout;
  Timer? _disconnectRecoveryTimer;

  final List<CallSignal> _pendingIceCandidates = <CallSignal>[];

  // Firebase child events can arrive faster than asynchronous WebRTC operations
  // complete. Serialize processing so offer/answer/ICE operations cannot race.
  Future<void> _signalQueue = Future<void>.value();

  // Firebase delivery is at-least-once from the application's perspective.
  // Keep a short-lived identity set so duplicate ICE events are harmless.
  final Set<String> _handledIceCandidateKeys = <String>{};

  void _setState(VoiceCallSessionState value) {
    _state = value;

    if (value == VoiceCallSessionState.connected ||
        value == VoiceCallSessionState.ended ||
        value == VoiceCallSessionState.failed) {
      _connectionTimeout?.cancel();
      _connectionTimeout = null;

      _disconnectRecoveryTimer?.cancel();
      _disconnectRecoveryTimer = null;
    }

    onStateChanged?.call(value);
  }

  void _startConnectionTimeout() {
    _connectionTimeout?.cancel();

    _connectionTimeout = Timer(const Duration(seconds: 45), () {
      if (_state == VoiceCallSessionState.connecting) {
        _setState(VoiceCallSessionState.failed);
        unawaited(endCall());
      }
    });
  }

  void _subscribe() {
    if (_subscribed) {
      return;
    }

    _signaling.subscribe(localUserId, _handleSignal);

    _subscribed = true;
  }

  void _unsubscribe() {
    if (!_subscribed) {
      return;
    }

    _signaling.unsubscribe(localUserId, _handleSignal);

    _subscribed = false;
  }

  Future<void> startOutgoingCall() async {
    if (_state != VoiceCallSessionState.idle || _outgoingStarted || _ending) {
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: localUserId,
      secondUserId: remoteUserId,
    )) {
      _setState(VoiceCallSessionState.failed);
      return;
    }

    _outgoingStarted = true;

    try {
      _setState(VoiceCallSessionState.connecting);

      _startConnectionTimeout();

      _subscribe();
      _voice.onConnectionStateChanged = _handleConnectionState;

      _voice.onLocalIceCandidate = (candidate) {
        unawaited(_sendIceCandidate(candidate));
      };

      await _voice.prepareLocalCall();

      final offer = await _voice.createOffer();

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
      _setState(VoiceCallSessionState.failed);
      await _cleanupFailedStartup();
    }
  }

  Future<void> startIncomingCall() async {
    if (_state != VoiceCallSessionState.idle || _incomingStarted || _ending) {
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: localUserId,
      secondUserId: remoteUserId,
    )) {
      _setState(VoiceCallSessionState.failed);
      return;
    }

    _incomingStarted = true;

    try {
      _setState(VoiceCallSessionState.connecting);
      _startConnectionTimeout();

      // onChildAdded delivers both existing signals and newly created
      // signals exactly once after subscription.
      _subscribe();

      _voice.onConnectionStateChanged = _handleConnectionState;

      _voice.onLocalIceCandidate = (candidate) {
        unawaited(_sendIceCandidate(candidate));
      };
    } catch (_) {
      _setState(VoiceCallSessionState.failed);
      await _cleanupFailedStartup();
    }
  }

  Future<void> _cleanupFailedStartup() async {
    _connectionTimeout?.cancel();
    _connectionTimeout = null;
    _disconnectRecoveryTimer?.cancel();
    _disconnectRecoveryTimer = null;

    _unsubscribe();
    _pendingIceCandidates.clear();
    _handledIceCandidateKeys.clear();

    try {
      await _voice.endCall();
    } catch (_) {
      // Failed startup cleanup is best-effort.
    }
  }

  void _handleConnectionState(RTCPeerConnectionState state) {
    if (_ending || _state == VoiceCallSessionState.ended) {
      return;
    }

    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _disconnectRecoveryTimer?.cancel();
        _disconnectRecoveryTimer = null;
        _setState(VoiceCallSessionState.connected);
        break;

      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        _disconnectRecoveryTimer?.cancel();

        _disconnectRecoveryTimer = Timer(const Duration(seconds: 12), () {
          if (_ending || _state != VoiceCallSessionState.connected) {
            return;
          }

          _setState(VoiceCallSessionState.failed);
          unawaited(endCall());
        });
        break;

      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _disconnectRecoveryTimer?.cancel();
        _disconnectRecoveryTimer = null;

        _setState(VoiceCallSessionState.failed);
        unawaited(endCall());
        break;

      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        _disconnectRecoveryTimer?.cancel();
        _disconnectRecoveryTimer = null;

        if (_state != VoiceCallSessionState.ended) {
          _setState(VoiceCallSessionState.ended);
        }
        break;

      default:
        break;
    }
  }

  Future<void> _handleSignal(CallSignal signal) {
    // Queue every incoming event behind the previous WebRTC operation.
    // Without this, multiple ICE events or an answer arriving immediately after
    // an offer can race peer-connection state changes.
    _signalQueue = _signalQueue
        .catchError((_) {
          // A previous malformed event must never permanently poison the queue.
        })
        .then<void>((_) => _processSignal(signal));

    return _signalQueue;
  }

  Future<void> _processSignal(CallSignal signal) async {
    if (_ending ||
        _state == VoiceCallSessionState.ended ||
        _state == VoiceCallSessionState.failed) {
      return;
    }

    if (signal.callId != callId ||
        signal.fromUserId != remoteUserId ||
        signal.toUserId != localUserId) {
      return;
    }

    if (!SafetyService.instance.canInteract(
      firstUserId: localUserId,
      secondUserId: remoteUserId,
    )) {
      if (!_ending && _state != VoiceCallSessionState.ended) {
        await endCall(sendSignal: false);
      }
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
      if (!_ending && _state != VoiceCallSessionState.ended) {
        _setState(VoiceCallSessionState.failed);
        unawaited(endCall(sendSignal: false));
      }
    }
  }

  Future<void> _handleOffer(CallSignal signal) async {
    if (_offerHandled || _ending) {
      return;
    }

    final sdp = signal.sdp;

    if (sdp == null || sdp.isEmpty) {
      return;
    }

    _offerHandled = true;

    _voice.onLocalIceCandidate = (candidate) {
      unawaited(_sendIceCandidate(candidate));
    };

    await _voice.prepareLocalCall();
    await _flushPendingIceCandidates();

    final answer = await _voice.acceptRemoteOffer(
      RTCSessionDescription(sdp, 'offer'),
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

  Future<void> _handleAnswer(CallSignal signal) async {
    if (_answerHandled || _ending) {
      return;
    }

    final sdp = signal.sdp;

    if (sdp == null || sdp.isEmpty) {
      return;
    }

    _answerHandled = true;

    await _voice.setRemoteAnswer(RTCSessionDescription(sdp, 'answer'));

    await _flushPendingIceCandidates();
  }

  Future<void> _handleIceCandidate(CallSignal signal) async {
    if (_ending ||
        _state == VoiceCallSessionState.ended ||
        _state == VoiceCallSessionState.failed) {
      return;
    }

    final candidate = signal.candidate;

    if (candidate == null || candidate.isEmpty) {
      return;
    }

    final candidateKey = [
      candidate,
      signal.sdpMid ?? '',
      signal.sdpMLineIndex?.toString() ?? '',
    ].join('|');

    // Ignore duplicate Firebase deliveries of the same ICE candidate.
    if (!_handledIceCandidateKeys.add(candidateKey)) {
      return;
    }

    if (!_voice.hasPeerConnection) {
      _pendingIceCandidates.add(signal);
      return;
    }

    await _voice.addRemoteCandidate(
      RTCIceCandidate(candidate, signal.sdpMid, signal.sdpMLineIndex),
    );
  }

  Future<void> _flushPendingIceCandidates() async {
    if (!_voice.hasPeerConnection || _pendingIceCandidates.isEmpty) {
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
        RTCIceCandidate(candidate, signal.sdpMid, signal.sdpMLineIndex),
      );
    }
  }

  Future<void> _sendIceCandidate(RTCIceCandidate candidate) async {
    if (_ending ||
        _state == VoiceCallSessionState.ended ||
        _state == VoiceCallSessionState.failed) {
      return;
    }

    final candidateValue = candidate.candidate;

    if (candidateValue == null || candidateValue.isEmpty) {
      return;
    }

    try {
      await _signaling.send(
        CallSignal(
          callId: callId,
          fromUserId: localUserId,
          toUserId: remoteUserId,
          type: CallSignalType.iceCandidate,
          candidate: candidateValue,
          sdpMid: candidate.sdpMid,
          sdpMLineIndex: candidate.sdpMLineIndex,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      // ICE gathering can continue with additional candidates.
      // The connection timeout will handle a genuinely unrecoverable
      // signaling failure.
    }
  }

  Future<void> endCall({bool sendSignal = true}) async {
    if (_ending || _state == VoiceCallSessionState.ended) {
      return;
    }

    _ending = true;
    _connectionTimeout?.cancel();
    _connectionTimeout = null;
    _disconnectRecoveryTimer?.cancel();
    _disconnectRecoveryTimer = null;

    // Stop processing any queued ICE/signaling work immediately.
    _pendingIceCandidates.clear();

    try {
      if (sendSignal && !_endSignalSent) {
        _endSignalSent = true;

        try {
          await _signaling.send(
            CallSignal(
              callId: callId,
              fromUserId: localUserId,
              toUserId: remoteUserId,
              type: CallSignalType.end,
              createdAt: DateTime.now(),
            ),
          );
        } catch (_) {
          // Local cleanup must still happen if the remote end signal
          // cannot be delivered.
        }
      }

      _unsubscribe();
      _pendingIceCandidates.clear();
      _handledIceCandidateKeys.clear();

      await _voice.endCall();

      try {
        await _signaling.clearCall(localUserId, callId);
      } catch (_) {
        // Best-effort Firebase cleanup.
      }

      _setState(VoiceCallSessionState.ended);
    } finally {
      _ending = false;
    }
  }

  Future<void> dispose() async {
    _connectionTimeout?.cancel();
    _connectionTimeout = null;
    _disconnectRecoveryTimer?.cancel();
    _disconnectRecoveryTimer = null;

    if (_state != VoiceCallSessionState.ended) {
      await endCall(sendSignal: false);
      return;
    }

    _unsubscribe();
    _pendingIceCandidates.clear();
    _handledIceCandidateKeys.clear();
    await _voice.dispose();
  }
}
