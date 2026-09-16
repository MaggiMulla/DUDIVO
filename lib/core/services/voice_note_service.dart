
import 'package:flutter/services.dart';

class VoiceNoteService {
  VoiceNoteService._();

  static final VoiceNoteService instance = VoiceNoteService._();

  static const MethodChannel _channel =
      MethodChannel('dudivo/voice_notes');

  Future<String?> startRecording() async {
    final value =
        await _channel.invokeMethod<String>('startRecording');
    return value;
  }

  Future<String?> stopRecording() async {
    final value =
        await _channel.invokeMethod<String>('stopRecording');
    return value;
  }

  Future<void> play(String path) async {
    await _channel.invokeMethod<void>(
      'play',
      <String, dynamic>{'path': path},
    );
  }

  Future<void> stop() async {
    await _channel.invokeMethod<void>('stop');
  }
}
