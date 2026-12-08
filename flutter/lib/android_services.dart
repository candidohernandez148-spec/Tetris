import 'dart:convert';

import 'package:flutter/services.dart';

class AndroidServices {
  static const _channel = MethodChannel('tetris/android');

  static Future<bool> isSoundEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isSoundEnabled') ?? true;
    } on MissingPluginException {
      return true;
    }
  }

  static Future<void> setSoundEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setSoundEnabled', {'enabled': enabled});
    } on MissingPluginException {
      // La interfaz sigue funcionando durante pruebas sin host Android.
    }
  }

  static Future<void> playTone(int frequency, {int durationMs = 70}) async {
    try {
      await _channel.invokeMethod<void>('playTone', {
        'frequency': frequency,
        'durationMs': durationMs,
      });
    } on MissingPluginException {
      // No hay salida de audio nativa en pruebas de escritorio.
    }
  }

  static Future<void> playEffect(String event) async {
    try {
      await _channel.invokeMethod<void>('playEffect', {'event': event});
    } on MissingPluginException {
      // Los efectos nativos solo están disponibles en Android.
    }
  }

  static Future<Map<String, dynamic>> getAudioStatus() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getAudioStatus');
      return result ?? const <String, dynamic>{};
    } on MissingPluginException {
      return const <String, dynamic>{};
    } on PlatformException {
      return const <String, dynamic>{};
    }
  }

  static Future<void> playMusic(String track) async {
    try {
      await _channel.invokeMethod<void>('playMusic', {'track': track});
    } on MissingPluginException {
      // Música disponible solo en Android.
    } on PlatformException {
      // La pantalla de inicio informa cuando faltan recursos de audio.
    }
  }

  static Future<void> playJingle(String track) async {
    try {
      await _channel.invokeMethod<void>('playJingle', {'track': track});
    } on MissingPluginException {
      // Los jingles locales solo están disponibles en Android.
    } on PlatformException {
      // El jingle ausente no debe interrumpir la partida.
    }
  }

  static Future<void> pauseMusic() async {
    try {
      await _channel.invokeMethod<void>('pauseMusic');
    } on MissingPluginException {
      // Pausa nativa disponible solo en Android.
    }
  }

  static Future<void> resumeMusic() async {
    try {
      await _channel.invokeMethod<void>('resumeMusic');
    } on MissingPluginException {
      // Reanudación nativa disponible solo en Android.
    }
  }

  static Future<void> stopMusic() async {
    try {
      await _channel.invokeMethod<void>('stopMusic');
    } on MissingPluginException {
      // Música disponible solo en Android.
    }
  }

  static Future<void> saveGame(List<int> state) async {
    await _channel.invokeMethod<void>('saveGame', {'state': base64Encode(state)});
  }

  static Future<List<int>?> loadGame() async {
    final encoded = await _channel.invokeMethod<String>('loadGame');
    if (encoded == null || encoded.isEmpty) return null;
    try {
      return base64Decode(encoded);
    } on FormatException {
      await clearGame();
      return null;
    }
  }

  static Future<void> clearGame() async {
    await _channel.invokeMethod<void>('clearGame');
  }

  static Future<void> vibrate() async {
    try {
      await _channel.invokeMethod<void>('vibrate');
    } on MissingPluginException {
      // Sin vibración fuera de Android.
    }
  }

  static Future<void> saveRecord({
    required String name,
    required int score,
    required int level,
  }) async {
    await _channel.invokeMethod<void>('saveRecord', {
      'name': name,
      'score': score,
      'level': level,
    });
  }

  static Future<List<Map<String, dynamic>>> loadRecords() async {
    final result = await _channel.invokeListMethod<Map<dynamic, dynamic>>('loadRecords');
    return (result ?? const [])
        .map((entry) => entry.map((key, value) => MapEntry(key.toString(), value)))
        .toList();
  }
}
