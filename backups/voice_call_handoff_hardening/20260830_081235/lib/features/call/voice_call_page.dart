import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/models/call_request.dart';
import '../../core/services/call_request_service.dart';
import '../../core/services/voice_call_session.dart';

class VoiceCallPage extends StatefulWidget {
  final String callId;
  final String localUserId;
  final String remoteUserId;
  final String remoteName;
  final bool outgoing;

  /// When true, an outgoing caller waits until the receiver accepts.
  final bool waitForAcceptance;

  const VoiceCallPage({
    super.key,
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
    required this.remoteName,
    required this.outgoing,
    this.waitForAcceptance = false,
  });

  @override
  State<VoiceCallPage> createState() => _VoiceCallPageState();
}

class _VoiceCallPageState extends State<VoiceCallPage> {
  late final VoiceCallSession _session;

  VoiceCallSessionState _state = VoiceCallSessionState.idle;

  StreamSubscription<CallRequest?>? _requestSubscription;

  Timer? _acceptanceTimeout;

  bool _ending = false;
  bool _microphoneMuted = false;
  bool _waitingForAcceptance = false;
  bool _callStarted = false;

  // Prevent late Firebase request events from changing the lifecycle after
  // this call page has already started closing.
  bool _requestFinished = false;

  @override
  void initState() {
    super.initState();

    _session = VoiceCallSession(
      callId: widget.callId,
      localUserId: widget.localUserId,
      remoteUserId: widget.remoteUserId,
    );

    _state = _session.state;

    _session.onStateChanged = (state) {
      if (!mounted) return;

      setState(() {
        _state = state;
      });

      if (state == VoiceCallSessionState.ended && !_ending) {
        Navigator.of(context).pop();
      }
    };

    _startLifecycle();
  }

  Future<void> _startLifecycle() async {
    if (widget.outgoing && widget.waitForAcceptance) {
      _waitForAcceptance();
      return;
    }

    await _startWebRtcCall();
  }

  void _waitForAcceptance() {
    _waitingForAcceptance = true;

    _acceptanceTimeout = Timer(const Duration(seconds: 60), () async {
      if (!_waitingForAcceptance ||
          _callStarted ||
          _ending ||
          _requestFinished) {
        return;
      }

      await _finishWaitingCall(
        'No response. The call request expired.',
        removeRequest: true,
      );
    });

    _requestSubscription = CallRequestService.instance
        .watchRequest(widget.callId)
        .listen((request) async {
          if (!mounted ||
              _callStarted ||
              !_waitingForAcceptance ||
              _ending ||
              _requestFinished) {
            return;
          }

          if (request == null) {
            await _finishWaitingCall(
              'Call request is no longer available.',
              removeRequest: false,
            );
            return;
          }

          switch (request.status) {
            case CallRequestStatus.pending:
              break;

            case CallRequestStatus.accepted:
              // Ignore an acceptance event that arrives after cancellation
              // or another terminal lifecycle transition.
              if (_ending || _requestFinished) {
                return;
              }

              _acceptanceTimeout?.cancel();
              _acceptanceTimeout = null;
              _waitingForAcceptance = false;

              if (mounted) {
                setState(() {});
              }

              await _startWebRtcCall();
              break;

            case CallRequestStatus.declined:
              if (_requestFinished) {
                return;
              }

              _requestFinished = true;

              await _finishWaitingCall(
                '${widget.remoteName} declined the call.',
                removeRequest: true,
              );
              break;
          }
        });

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _startWebRtcCall() async {
    if (_callStarted || _ending || _requestFinished) {
      return;
    }

    _callStarted = true;

    if (mounted) {
      setState(() {});
    }

    if (widget.outgoing) {
      await _session.startOutgoingCall();
      return;
    }

    await _session.startIncomingCall();
  }

  Future<void> _finishWaitingCall(
    String message, {
    required bool removeRequest,
  }) async {
    if (_ending) {
      return;
    }

    _requestFinished = true;
    _waitingForAcceptance = false;
    _acceptanceTimeout?.cancel();
    _acceptanceTimeout = null;

    if (removeRequest) {
      try {
        await CallRequestService.instance.remove(widget.callId);
      } catch (_) {
        // Cleanup failure should not trap the user.
      }
    }

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );

    Navigator.of(context).pop();
  }

  Future<void> _toggleMicrophone() async {
    if (_ending || !_callStarted) {
      return;
    }

    await _session.voice.toggleMicrophone();

    if (!mounted) {
      return;
    }

    setState(() {
      _microphoneMuted = _session.voice.isMicrophoneMuted;
    });
  }

  Future<void> _endCall() async {
    if (_ending) return;

    _requestFinished = true;

    setState(() {
      _ending = true;
    });

    _acceptanceTimeout?.cancel();
    _acceptanceTimeout = null;

    await _requestSubscription?.cancel();
    _requestSubscription = null;

    try {
      if (_callStarted) {
        await _session.endCall();
      } else {
        await CallRequestService.instance.remove(widget.callId);
      }
    } catch (_) {
      // Continue closing the call UI even if cleanup fails.
    }

    try {
      await CallRequestService.instance.removeIfFinished(widget.callId);
    } catch (_) {
      // Best-effort request cleanup.
    }

    if (!mounted) return;

    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _acceptanceTimeout?.cancel();
    _requestSubscription?.cancel();
    _session.dispose();

    super.dispose();
  }

  String get _statusText {
    if (_waitingForAcceptance) {
      return 'Waiting for ${widget.remoteName} to accept…';
    }

    switch (_state) {
      case VoiceCallSessionState.idle:
        return 'Preparing call…';

      case VoiceCallSessionState.connecting:
        return widget.outgoing
            ? 'Connecting to ${widget.remoteName}…'
            : 'Connecting…';

      case VoiceCallSessionState.connected:
        return 'Connected';

      case VoiceCallSessionState.ended:
        return 'Call ended';

      case VoiceCallSessionState.failed:
        return 'Call failed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final connected = _state == VoiceCallSessionState.connected;

    final failed = _state == VoiceCallSessionState.failed;

    final waiting = _waitingForAcceptance && !_callStarted;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_ending) {
          _endCall();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(waiting ? 'Calling' : 'Voice Call'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: waiting ? 1.06 : 1,
                    duration: const Duration(milliseconds: 700),
                    child: CircleAvatar(
                      radius: 58,
                      child: Icon(
                        connected
                            ? Icons.call_rounded
                            : waiting
                            ? Icons.ring_volume_rounded
                            : Icons.person_rounded,
                        size: 52,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    widget.remoteName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: .65),
                    ),
                  ),
                  if (failed) ...[
                    const SizedBox(height: 14),
                    const Text(
                      'The connection could not be established.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 40),
                  if (connected) ...[
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: IconButton.filled(
                        onPressed: _ending ? null : _toggleMicrophone,
                        tooltip: _microphoneMuted
                            ? 'Unmute microphone'
                            : 'Mute microphone',
                        icon: Icon(
                          _microphoneMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _microphoneMuted ? 'Microphone off' : 'Microphone on',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 32),
                  ],
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: FilledButton(
                      onPressed: _ending ? null : _endCall,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                      ),
                      child: Icon(
                        _ending
                            ? Icons.hourglass_top_rounded
                            : waiting
                            ? Icons.close_rounded
                            : Icons.call_end_rounded,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    waiting ? 'Cancel request' : 'End call',
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
