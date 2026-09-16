import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Handles the WebRTC audio connection for a DUDIVO voice call.
///
/// Signaling is intentionally kept outside this service.
class VoiceCallService {
  VoiceCallService({List<Map<String, dynamic>>? iceServers})
    : _iceServers =
          iceServers ??
          const <Map<String, dynamic>>[
            <String, dynamic>{
              'urls': <String>[
                'stun:stun.l.google.com:19302',
                'stun:stun1.l.google.com:19302',
                'stun:stun2.l.google.com:19302',
                'stun:stun3.l.google.com:19302',
                'stun:stun4.l.google.com:19302',
              ],
            },
          ];

  final List<Map<String, dynamic>> _iceServers;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  String? _remoteStreamId;

  final List<RTCIceCandidate> _pendingRemoteCandidates = <RTCIceCandidate>[];

  bool _remoteDescriptionSet = false;
  bool _localAudioTracksAdded = false;

  /// Called whenever WebRTC discovers a local ICE candidate.
  void Function(RTCIceCandidate candidate)? onLocalIceCandidate;

  /// Called when remote audio becomes available.
  void Function(MediaStream stream)? onRemoteStream;

  /// Called whenever the WebRTC peer connection changes state.
  void Function(RTCPeerConnectionState state)? onConnectionStateChanged;

  bool get hasLocalAudio => _localStream != null;

  bool get hasPeerConnection => _peerConnection != null;

  bool get hasRemoteAudio => _remoteStream != null;

  bool get isMicrophoneMuted {
    final stream = _localStream;
    if (stream == null) {
      return false;
    }

    final tracks = stream.getAudioTracks();
    if (tracks.isEmpty) {
      return false;
    }

    return tracks.every((track) => !track.enabled);
  }

  Future<void> setMicrophoneMuted(bool muted) async {
    final stream = _localStream;
    if (stream == null) {
      return;
    }

    for (final track in stream.getAudioTracks()) {
      track.enabled = !muted;
    }
  }

  Future<void> toggleMicrophone() async {
    await setMicrophoneMuted(!isMicrophoneMuted);
  }

  MediaStream? get localStream => _localStream;

  MediaStream? get remoteStream => _remoteStream;

  RTCPeerConnection? get peerConnection => _peerConnection;

  Future<MediaStream> startLocalAudio() async {
    if (_localStream != null) {
      return _localStream!;
    }

    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });

    _localStream = stream;

    return stream;
  }

  Future<RTCPeerConnection> openPeerConnection() async {
    if (_peerConnection != null) {
      return _peerConnection!;
    }

    final configuration = <String, dynamic>{
      'sdpSemantics': 'unified-plan',
      'iceServers': _iceServers,
      'iceTransportPolicy': 'all',
      'iceCandidatePoolSize': 10,
    };

    final connection = await createPeerConnection(configuration);

    connection.onIceCandidate = (candidate) {
      onLocalIceCandidate?.call(candidate);
    };

    connection.onConnectionState = (state) {
      onConnectionStateChanged?.call(state);
    };

    connection.onIceConnectionState = (state) {
      switch (state) {
        case RTCIceConnectionState.RTCIceConnectionStateConnected:
        case RTCIceConnectionState.RTCIceConnectionStateCompleted:
          onConnectionStateChanged?.call(
            RTCPeerConnectionState.RTCPeerConnectionStateConnected,
          );
          break;

        case RTCIceConnectionState.RTCIceConnectionStateFailed:
          onConnectionStateChanged?.call(
            RTCPeerConnectionState.RTCPeerConnectionStateFailed,
          );
          break;

        case RTCIceConnectionState.RTCIceConnectionStateClosed:
          onConnectionStateChanged?.call(
            RTCPeerConnectionState.RTCPeerConnectionStateClosed,
          );
          break;

        default:
          break;
      }
    };

    connection.onTrack = (event) {
      if (event.streams.isEmpty) {
        return;
      }

      final stream = event.streams.first;

      // WebRTC can fire onTrack more than once for the same stream.
      // Do not repeatedly notify the UI with an identical remote stream.
      if (_remoteStreamId == stream.id && identical(_remoteStream, stream)) {
        return;
      }

      _remoteStream = stream;
      _remoteStreamId = stream.id;
      onRemoteStream?.call(stream);
    };

    _peerConnection = connection;

    return connection;
  }

  /// Prepares a WebRTC peer connection for receiving audio only.
  ///
  /// Circle listeners use this path so joining a Circle never opens the
  /// microphone merely because another participant is speaking.
  Future<RTCPeerConnection> prepareReceiveOnlyCall() async {
    return openPeerConnection();
  }

  Future<RTCPeerConnection> prepareLocalCall() async {
    final stream = await startLocalAudio();
    final connection = await openPeerConnection();

    // prepareLocalCall() may be called more than once during the
    // offer/answer lifecycle. Never add the same local tracks twice.
    if (!_localAudioTracksAdded) {
      for (final track in stream.getAudioTracks()) {
        await connection.addTrack(track);
      }

      _localAudioTracksAdded = true;
    }

    return connection;
  }

  Future<RTCSessionDescription> createOffer() async {
    final connection = await prepareLocalCall();

    final offer = await connection.createOffer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': 0,
    });

    await connection.setLocalDescription(offer);

    return offer;
  }

  Future<void> setRemoteAnswer(RTCSessionDescription answer) async {
    final connection = _peerConnection;

    if (connection == null) {
      throw StateError(
        'Cannot set a remote answer before creating a peer connection.',
      );
    }

    await connection.setRemoteDescription(answer);
    _remoteDescriptionSet = true;
    await _flushPendingRemoteCandidates();
  }

  Future<RTCSessionDescription> acceptRemoteOffer(
    RTCSessionDescription offer, {
    bool receiveOnly = false,
  }) async {
    final connection = receiveOnly
        ? await prepareReceiveOnlyCall()
        : await prepareLocalCall();

    await connection.setRemoteDescription(offer);
    _remoteDescriptionSet = true;

    await _flushPendingRemoteCandidates();

    final answer = await connection.createAnswer({
      'offerToReceiveAudio': 1,
      'offerToReceiveVideo': 0,
    });

    await connection.setLocalDescription(answer);

    return answer;
  }

  Future<void> addRemoteCandidate(RTCIceCandidate candidate) async {
    final connection = _peerConnection;

    if (connection == null) {
      _pendingRemoteCandidates.add(candidate);
      return;
    }

    if (!_remoteDescriptionSet) {
      _pendingRemoteCandidates.add(candidate);
      return;
    }

    await connection.addCandidate(candidate);
  }

  Future<void> _flushPendingRemoteCandidates() async {
    final connection = _peerConnection;

    if (connection == null || !_remoteDescriptionSet) {
      return;
    }

    if (_pendingRemoteCandidates.isEmpty) {
      return;
    }

    final pending = List<RTCIceCandidate>.from(_pendingRemoteCandidates);

    _pendingRemoteCandidates.clear();

    for (final candidate in pending) {
      await connection.addCandidate(candidate);
    }
  }

  Future<void> endCall() async {
    final connection = _peerConnection;

    // Detach all local state first so repeated cleanup calls cannot reuse
    // a half-closed peer connection or stale media stream.
    _peerConnection = null;
    _remoteStream = null;
    _remoteDescriptionSet = false;
    _localAudioTracksAdded = false;
    _pendingRemoteCandidates.clear();

    try {
      if (connection != null) {
        try {
          await connection.close();
        } catch (_) {
          // Continue cleanup even if the native peer connection is already
          // closed or the platform reports a close failure.
        }

        try {
          await connection.dispose();
        } catch (_) {
          // Native resources are best-effort at this point. Local media
          // cleanup below must still always happen.
        }
      }
    } finally {
      await stopLocalAudio();
    }
  }

  Future<void> stopLocalAudio() async {
    final stream = _localStream;
    _localStream = null;

    if (stream == null) {
      return;
    }

    for (final track in stream.getTracks()) {
      try {
        await track.stop();
      } catch (_) {
        // Continue stopping the remaining tracks.
      }
    }

    try {
      await stream.dispose();
    } catch (_) {
      // The stream may already have been disposed by the platform.
    }
  }

  Future<void> dispose() async {
    await endCall();
  }
}
