
package com.dudivo.app

import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "dudivo/voice_notes"

    private var recorder: MediaRecorder? = null
    private var player: MediaPlayer? = null
    private var recordingFile: File? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startRecording" -> startRecording(result)
                "stopRecording" -> stopRecording(result)
                "play" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Voice note path is empty.", null)
                    } else {
                        play(path, result)
                    }
                }
                "stop" -> {
                    stopPlayer()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startRecording(result: MethodChannel.Result) {
        try {
            stopRecorder()

            val directory = File(filesDir, "voice_notes")
            if (!directory.exists()) {
                directory.mkdirs()
            }

            val file = File(
                directory,
                "voice_${System.currentTimeMillis()}.m4a"
            )

            val newRecorder = MediaRecorder(this)

            newRecorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            newRecorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            newRecorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            newRecorder.setAudioEncodingBitRate(64000)
            newRecorder.setAudioSamplingRate(44100)
            newRecorder.setOutputFile(file.absolutePath)
            newRecorder.prepare()
            newRecorder.start()

            recorder = newRecorder
            recordingFile = file

            result.success(file.absolutePath)
        } catch (e: Exception) {
            stopRecorder()
            result.error(
                "RECORDING_START_FAILED",
                e.message ?: "Unable to start recording.",
                null
            )
        }
    }

    private fun stopRecording(result: MethodChannel.Result) {
        try {
            val file = recordingFile
            stopRecorder()

            if (file == null || !file.exists() || file.length() == 0L) {
                result.error(
                    "EMPTY_RECORDING",
                    "No usable voice note was recorded.",
                    null
                )
                return
            }

            result.success(file.absolutePath)
        } catch (e: Exception) {
            stopRecorder()
            result.error(
                "RECORDING_STOP_FAILED",
                e.message ?: "Unable to stop recording.",
                null
            )
        }
    }

    private fun play(path: String, result: MethodChannel.Result) {
        try {
            stopPlayer()

            val file = File(path)
            if (!file.exists()) {
                result.error(
                    "VOICE_FILE_MISSING",
                    "Voice note is no longer available on this device.",
                    null
                )
                return
            }

            val newPlayer = MediaPlayer()
            newPlayer.setDataSource(file.absolutePath)
            newPlayer.setOnCompletionListener {
                it.release()
                if (player === it) {
                    player = null
                }
            }
            newPlayer.prepare()
            newPlayer.start()

            player = newPlayer
            result.success(null)
        } catch (e: Exception) {
            stopPlayer()
            result.error(
                "PLAYBACK_FAILED",
                e.message ?: "Unable to play voice note.",
                null
            )
        }
    }

    private fun stopRecorder() {
        try {
            recorder?.stop()
        } catch (_: Exception) {
        }

        try {
            recorder?.release()
        } catch (_: Exception) {
        }

        recorder = null
        recordingFile = null
    }

    private fun stopPlayer() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }

        try {
            player?.release()
        } catch (_: Exception) {
        }

        player = null
    }

    override fun onDestroy() {
        stopRecorder()
        stopPlayer()
        super.onDestroy()
    }
}
