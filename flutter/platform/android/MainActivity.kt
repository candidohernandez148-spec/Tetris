package com.candidohernandez.tetris

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.Executors
import kotlin.math.PI
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val channelName = "tetris/android"
    private val preferences by lazy { getSharedPreferences("tetris_local", MODE_PRIVATE) }
    private val audioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSoundEnabled" -> result.success(preferences.getBoolean("sound_enabled", true))
                    "setSoundEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        preferences.edit().putBoolean("sound_enabled", enabled).apply()
                        result.success(null)
                    }
                    "playTone" -> {
                        val frequency = (call.argument<Int>("frequency") ?: 440).coerceIn(60, 2000)
                        val duration = (call.argument<Int>("durationMs") ?: 70).coerceIn(10, 500)
                        if (preferences.getBoolean("sound_enabled", true)) playTone(frequency, duration)
                        result.success(null)
                    }
                    "vibrate" -> {
                        vibrate()
                        result.success(null)
                    }
                    "saveRecord" -> {
                        saveRecord(
                            call.argument<String>("name") ?: "PLAYER",
                            call.argument<Number>("score")?.toLong() ?: 0L,
                            call.argument<Number>("level")?.toInt() ?: 1,
                        )
                        result.success(null)
                    }
                    "loadRecords" -> result.success(loadRecords())
                    else -> result.notImplemented()
                }
            }
    }

    private fun playTone(frequency: Int, durationMs: Int) {
        audioExecutor.execute {
            val sampleRate = 22050
            val count = sampleRate * durationMs / 1000
            val samples = ShortArray(count) { index ->
                (sin(2.0 * PI * frequency * index / sampleRate) * 5000.0).toInt().toShort()
            }
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setBufferSizeInBytes(samples.size * 2)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
            try {
                track.play()
                track.write(samples, 0, samples.size, AudioTrack.WRITE_BLOCKING)
                track.stop()
            } finally {
                track.release()
            }
        }
    }

    private fun vibrate() {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Vibrator::class.java)
        }
        if (vibrator.hasVibrator()) {
            vibrator.vibrate(VibrationEffect.createOneShot(12, VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }

    private fun saveRecord(name: String, score: Long, level: Int) {
        val existing = loadRecordObjects()
        existing.add(JSONObject().put("name", name.take(12)).put("score", score).put("level", level))
        existing.sortWith(
            compareByDescending<JSONObject> { it.optLong("score") }
                .thenByDescending { it.optInt("level") },
        )
        val output = JSONArray()
        existing.take(7).forEach { output.put(it) }
        preferences.edit().putString("records", output.toString()).apply()
    }

    private fun loadRecordObjects(): MutableList<JSONObject> {
        val source = JSONArray(preferences.getString("records", "[]"))
        return MutableList(source.length()) { index -> source.getJSONObject(index) }
    }

    private fun loadRecords(): List<Map<String, Any>> =
        loadRecordObjects().map {
            mapOf(
                "name" to it.optString("name", "PLAYER"),
                "score" to it.optLong("score"),
                "level" to it.optInt("level", 1),
            )
        }

    override fun onDestroy() {
        audioExecutor.shutdownNow()
        super.onDestroy()
    }
}
