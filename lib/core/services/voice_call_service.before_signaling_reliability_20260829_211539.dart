import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Handles the WebRTC audio connection for a DUDIVO voice call.
///
/// Signaling is intentionally kept outside this service.
class VoiceCallService {
  VoiceCallService({
    List<Map<String, dynamic>>? iceServers,
  }) : _iceServers = iceServers ?? const [
          <String, dynamic>{
            'urls': <String>[
              'stun:stun.l.google.com:19302',
            ],
          },
        ];

  final List<Map<String, dynamic>> _iceServers;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  final List<RTCIceCandidate> _pendingRemoteCandidates =
      <RTCIceCandidate>[];

  bool _remoteDescriptionSet = false;

  /// Called whenever WebRTC discovers a local ICE candidate.
  void Function(RTCIceCandidate candidate)? onLocalIceCandidate;

  /// Called when remote audio becomes available.
  void Function(MediaStream stream)? onRemoteStream;

  /// Called whenever the WebRTC peer connection changes state.
  void Function(RTCPeerConnectionState state)? onConnectionStateChanged;

  bool get hasLocalAudio =>
      _localStream != null;

  bool get hasPeerConnection =>
      _peerConnection != null;

  bool get hasRemoteAudio =>
      _remoteStream != null;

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

  MediaStream? get localStream =>
      _localStream;

  MediaStream? get remoteStream =>
      _remoteStream;

  RTCPeerConnection? get peerConnection =>
      _peerConnection;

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
    };

    final connection =
        await createPeerConnection(configuration);

    connection.onIceCandidate = (candidate) {
      onLocalIceCandidate?.call(candidate);
    };

    connection.onConnectionState = (state) {
      onConnectionStateChanged?.call(state);
    };

    connection.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        final stream = event.streams.first;

        _remoteStream = stream;

        onRemoteStream?.call(stream);
      }
    };

    _peerConnection = connection;

    return connection;
  }

  Future<RTCPeerConnection> prepareLocalCall() async {
    final stream = await startLocalAudio();
    final connection = await openPeerConnection();

    for (final track in stream.getAudioTracks()) {
      await connection.addTrack(track);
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

  Future<void> setRemoteAnswer(
    RTCSessionDescription answer,
  ) async {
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
    RTCSessionDescription offer,
  ) async {
    final connection = await prepareLocalCall();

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

  Future<void> addRemoteCandidate(
    RTCIceCandidate candidate,
  ) async {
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

    final pending = List<RTCIceCandidate>.from(
      _pendingRemoteCandidates,
    );

    _pendingRemoteCandidates.clear();

    for (final candidate in pending) {
      await connection.addCandidate(candidate);
    }
  }

  Future<void> endCall() async {
    final connection = _peerConnection;
    _peerConnection = null;

    if (connection != null) {
      await connection.close();
      await connection.dispose();
    }

    _remoteStream = null;
    _remoteDescriptionSet = false;
    _pendingRemoteCandidates.clear();

    await stopLocalAudio();
  }

  Future<void> stopLocalAudio() async {
    final stream = _localStream;
    _localStream = null;

    if (stream == null) {
      return;
    }

    for (final track in stream.getTracks()) {
      await track.stop();
    }

    await stream.dispose();
  }

  Future<void> dispose() async {
    await endCall();
  }
}
