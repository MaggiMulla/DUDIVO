import 'package:flutter/material.dart';

import '../../core/services/voice_call_session.dart';

class VoiceCallPage extends StatefulWidget {
  final String callId;
  final String localUserId;
  final String remoteUserId;
  final String remoteName;
  final bool outgoing;

  const VoiceCallPage({
    super.key,
    required this.callId,
    required this.localUserId,
    required this.remoteUserId,
    required this.remoteName,
    required this.outgoing,
  });

  @override
  State<VoiceCallPage> createState() => _VoiceCallPageState();
}

class _VoiceCallPageState extends State<VoiceCallPage> {
  late final VoiceCallSession _session;

  VoiceCallSessionState _state = VoiceCallSessionState.idle;
  bool _ending = false;
  bool _microphoneMuted = false;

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

    _start();
  }

  Future<void> _start() async {
    if (widget.outgoing) {
      await _session.startOutgoingCall();
      return;
    }

    await _session.startIncomingCall();
  }

  Future<void> _toggleMicrophone() async {
    if (_ending) {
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

    setState(() {
      _ending = true;
    });

    await _session.endCall();

    if (!mounted) return;

    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  String get _statusText {
    switch (_state) {
      case VoiceCallSessionState.idle:
        return 'Preparing call…';
      case VoiceCallSessionState.connecting:
        return widget.outgoing
            ? 'Calling ${widget.remoteName}…'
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_ending) {
          _endCall();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Voice Call'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 52,
                    child: Icon(
                      connected
                          ? Icons.call_rounded
                          : Icons.person_rounded,
                      size: 48,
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
                      color: theme.colorScheme.onSurface.withValues(
                        alpha: .65,
                      ),
                    ),
                  ),
                  if (failed) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Please try the call again.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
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
                      _microphoneMuted
                          ? 'Microphone off'
                          : 'Microphone on',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: 32),
                  ],

                  SizedBox(
                    width: 72,
                    height: 72,
                    child: FilledButton(
                      onPressed: _ending ? null : _endCall,
                      style: FilledButton.styleFrom(
                        shape: const CircleBorder(),
                      ),
                      child: Icon(
                        _ending
                            ? Icons.hourglass_top_rounded
                            : Icons.call_end_rounded,
                        size: 30,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'End call',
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
