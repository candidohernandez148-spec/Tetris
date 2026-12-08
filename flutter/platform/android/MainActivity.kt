package com.candidohernandez.tetris

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.MediaPlayer
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.sin
import kotlin.math.pow

class MainActivity : FlutterActivity() {
    private val requiredAudioTracks = listOf(
        "title_screen.ogg",
        "a_type_music_v1_0.ogg",
        "a_type_music_v1_1.ogg",
        "b_type_music.ogg",
        "c_type_music.ogg",
        "ranking.ogg",
        "stage_clear.ogg",
        "game_over.ogg",
        "unknown_jingle.ogg",
        "rocket_launch.ogg",
        "danger_2_player.ogg",
        "game_over_2_player.ogg",
        "round_over_2_player.ogg",
        "level_9_ending_1.ogg",
        "level_9_ending_2.ogg",
        "level_9_ending_3.ogg",
        "level_9_ending_4.ogg",
        "level_9_ending_5.ogg",
    )
    private val channelName = "tetris/android"
    private val preferences by lazy { getSharedPreferences("tetris_local", MODE_PRIVATE) }
    private val audioExecutor = Executors.newSingleThreadExecutor()
    private val audioCleanupExecutor = Executors.newSingleThreadScheduledExecutor()
    private val musicExecutor = Executors.newSingleThreadExecutor()
    @Volatile private var musicPlayer: MediaPlayer? = null
    @Volatile private var jinglePlayer: MediaPlayer? = null
    @Volatile private var currentMusicAsset: String? = null
    @Volatile private var musicPrepared = false
    @Volatile private var musicPaused = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSoundEnabled" -> result.success(preferences.getBoolean("sound_enabled", true))
                    "setSoundEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        preferences.edit().putBoolean("sound_enabled", enabled).apply()
                        if (!enabled) stopMusic()
                        result.success(null)
                    }
                    "playTone" -> {
                        val frequency = (call.argument<Int>("frequency") ?: 440).coerceIn(60, 2000)
                        val duration = (call.argument<Int>("durationMs") ?: 70).coerceIn(10, 500)
                        if (preferences.getBoolean("sound_enabled", true)) playTone(frequency, duration)
                        result.success(null)
                    }
                    "playEffect" -> {
                        val event = call.argument<String>("event") ?: "move"
                        if (preferences.getBoolean("sound_enabled", true)) playEffect(event)
                        result.success(null)
                    }
                    "vibrate" -> {
                        vibrate()
                        result.success(null)
                    }
                    "getAudioStatus" -> {
                        val available = assets.list("audio")
                            ?.filter { it.endsWith(".ogg", ignoreCase = true) }
                            ?.sorted()
                            ?: emptyList()
                        val availableSet = available.toSet()
                        val missing = requiredAudioTracks.filterNot { it in availableSet }.sorted()
                        result.success(mapOf(
                            "available" to available,
                            "missing" to missing,
                            "hasTitle" to ("title_screen.ogg" in availableSet),
                            "complete" to missing.isEmpty(),
                            "count" to available.size,
                        ))
                    }
                    "playMusic" -> {
                        val track = call.argument<String>("track") ?: "title_screen"
                        if (!preferences.getBoolean("sound_enabled", true)) {
                            result.success(null)
                        } else {
                            val exists = try {
                                assets.open("audio/$track.ogg").use { true }
                            } catch (_: Exception) {
                                false
                            }
                            if (!exists) {
                                result.error("AUDIO_ASSET_MISSING", "No se encontró audio/$track.ogg. Copia Tetris_audio_integracion.zip y vuelve a ejecutar el bootstrap.", null)
                            } else {
                                playMusic(track)
                                result.success(null)
                            }
                        }
                    }
                    "playJingle" -> {
                        val track = call.argument<String>("track") ?: "unknown_jingle"
                        if (!preferences.getBoolean("sound_enabled", true)) {
                            result.success(null)
                        } else {
                            val exists = try {
                                assets.open("audio/$track.ogg").use { true }
                            } catch (_: Exception) {
                                false
                            }
                            if (!exists) {
                                result.error("AUDIO_ASSET_MISSING", "No se encontró audio/$track.ogg.", null)
                            } else {
                                playJingle(track)
                                result.success(null)
                            }
                        }
                    }
                    "pauseMusic" -> {
                        pauseMusic()
                        result.success(null)
                    }
                    "resumeMusic" -> {
                        resumeMusic()
                        result.success(null)
                    }
                    "stopMusic" -> {
                        stopMusic()
                        result.success(null)
                    }
                    "saveGame" -> {
                        val state = call.argument<String>("state")
                        if (state.isNullOrBlank()) {
                            result.error("INVALID_STATE", "Estado de partida vacío", null)
                        } else {
                            preferences.edit().putString("saved_game", state).apply()
                            result.success(null)
                        }
                    }
                    "loadGame" -> result.success(preferences.getString("saved_game", null))
                    "clearGame" -> {
                        preferences.edit().remove("saved_game").apply()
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

    private fun resolveAudioFile(track: String): File {
        require(track.matches(Regex("[a-z0-9_]+"))) { "Nombre de pista no válido" }
        val folder = File(cacheDir, "tetris_audio").apply { mkdirs() }
        val target = File(folder, "$track.ogg")
        if (!target.exists() || target.length() == 0L) {
            assets.open("audio/$track.ogg").use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
        }
        return target
    }

    private fun playMusic(track: String) {
        musicExecutor.execute {
            synchronized(this) {
                if (currentMusicAsset == track && musicPlayer != null) {
                    musicPaused = false
                    if (musicPrepared && musicPlayer?.isPlaying == false) {
                        try { musicPlayer?.start() } catch (_: Exception) { }
                    }
                    return@synchronized
                }
                releasePlayer(musicPlayer)
                musicPlayer = null
                currentMusicAsset = null
                musicPrepared = false
                musicPaused = false
                try {
                    val player = MediaPlayer()
                    player.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_GAME)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build(),
                    )
                    player.setDataSource(resolveAudioFile(track).absolutePath)
                    player.isLooping = true
                    player.setOnPreparedListener { prepared ->
                        synchronized(this) {
                            if (musicPlayer === prepared) {
                                musicPrepared = true
                                if (!musicPaused) {
                                    try { prepared.start() } catch (_: Exception) { }
                                }
                            }
                        }
                    }
                    player.setOnErrorListener { failed, _, _ ->
                        synchronized(this) {
                            if (musicPlayer === failed) {
                                releasePlayer(failed)
                                musicPlayer = null
                                currentMusicAsset = null
                                musicPrepared = false
                            }
                        }
                        true
                    }
                    musicPlayer = player
                    currentMusicAsset = track
                    player.prepareAsync()
                } catch (_: Exception) {
                    musicPlayer = null
                    currentMusicAsset = null
                }
            }
        }
    }

    private fun playJingle(track: String) {
        musicExecutor.execute {
            synchronized(this) {
                releasePlayer(jinglePlayer)
                jinglePlayer = null
                try {
                    val player = MediaPlayer()
                    player.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_GAME)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build(),
                    )
                    player.setDataSource(resolveAudioFile(track).absolutePath)
                    player.isLooping = false
                    player.setOnCompletionListener { completed ->
                        synchronized(this) {
                            if (jinglePlayer === completed) {
                                releasePlayer(completed)
                                jinglePlayer = null
                            }
                        }
                    }
                    player.setOnErrorListener { failed, _, _ ->
                        synchronized(this) {
                            if (jinglePlayer === failed) {
                                releasePlayer(failed)
                                jinglePlayer = null
                            }
                        }
                        true
                    }
                    jinglePlayer = player
                    player.setOnPreparedListener { it.start() }
                    player.prepareAsync()
                } catch (_: Exception) {
                    jinglePlayer = null
                }
            }
        }
    }

    private fun releasePlayer(player: MediaPlayer?) {
        try {
            player?.setOnPreparedListener(null)
            player?.setOnCompletionListener(null)
            player?.setOnErrorListener(null)
            player?.release()
        } catch (_: Exception) {
        }
    }

    private fun pauseMusic() {
        musicExecutor.execute {
            synchronized(this) {
                musicPaused = true
                try {
                    if (musicPrepared && musicPlayer?.isPlaying == true) musicPlayer?.pause()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun resumeMusic() {
        musicExecutor.execute {
            synchronized(this) {
                musicPaused = false
                try {
                    val player = musicPlayer
                    if (player != null && musicPrepared && !player.isPlaying) {
                        player.start()
                    } else if (player == null && currentMusicAsset != null) {
                        playMusic(currentMusicAsset!!)
                    }
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun stopMusic() {
        musicExecutor.execute {
            synchronized(this) {
                releasePlayer(musicPlayer)
                releasePlayer(jinglePlayer)
                musicPlayer = null
                jinglePlayer = null
                currentMusicAsset = null
                musicPrepared = false
                musicPaused = false
            }
        }
    }

    // Efectos cortos sintetizados con onda cuadrada/pulso, cercanos al timbre APU de NES.
    private fun playEffect(event: String) {
        val pattern = when (event) {
            "move" -> listOf(440 to 28)
            "rotate" -> listOf(660 to 32, 880 to 42)
            "soft_drop" -> listOf(330 to 26)
            "piece_lock" -> listOf(220 to 48)
            "hard_drop" -> listOf(880 to 48, 440 to 62)
            "hold" -> listOf(523 to 38, 784 to 48)
            "pause" -> listOf(440 to 70, 330 to 100)
            "resume" -> listOf(330 to 55, 440 to 80)
            "line_clear_1" -> listOf(587 to 55, 784 to 75)
            "line_clear_2" -> listOf(659 to 48, 880 to 58, 1047 to 82)
            "line_clear_3" -> listOf(784 to 45, 988 to 55, 1175 to 90)
            "line_clear_4" -> listOf(784 to 42, 988 to 42, 1175 to 55, 1568 to 120)
            "level_up" -> listOf(523 to 55, 659 to 55, 784 to 85, 1047 to 110)
            "game_over" -> listOf(392 to 90, 330 to 110, 262 to 150, 196 to 220)
            else -> listOf(440 to 30)
        }
        audioExecutor.execute {
            val sampleRate = 22050
            val totalSamples = pattern.sumOf { sampleRate * it.second / 1000 + sampleRate * 8 / 1000 }
            val pcm = ShortArray(totalSamples)
            var offset = 0
            pattern.forEach { (frequency, durationMs) ->
                val count = sampleRate * durationMs / 1000
                for (i in 0 until count) {
                    val envelope = minOf(1.0, i / 90.0, (count - i) / 180.0).coerceAtLeast(0.0)
                    val phase = (i * frequency.toLong() * 2L / sampleRate) % 2L
                    val wave = if (phase == 0L) 1.0 else -1.0
                    pcm[offset++] = (wave * envelope * 3600.0).toInt().toShort()
                }
                offset += sampleRate * 8 / 1000
            }
            val track = try {
                AudioTrack.Builder()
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
                    .setBufferSizeInBytes(pcm.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
            } catch (_: Exception) {
                return@execute
            }
            var cleanupScheduled = false
            try {
                val written = track.write(pcm, 0, pcm.size)
                if (written > 0) {
                    track.play()
                    val durationMs = pcm.size * 1000L / sampleRate
                    audioCleanupExecutor.schedule({
                        try {
                            if (track.playState == AudioTrack.PLAYSTATE_PLAYING) track.stop()
                        } catch (_: Exception) {
                        } finally {
                            track.release()
                        }
                    }, durationMs + 25L, TimeUnit.MILLISECONDS)
                    cleanupScheduled = true
                }
            } catch (_: Exception) {
            } finally {
                if (!cleanupScheduled) track.release()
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
        synchronized(this) {
            releasePlayer(musicPlayer)
            releasePlayer(jinglePlayer)
            musicPlayer = null
            jinglePlayer = null
        }
        audioExecutor.shutdownNow()
        audioCleanupExecutor.shutdown()
        musicExecutor.shutdown()
        super.onDestroy()
    }
}
