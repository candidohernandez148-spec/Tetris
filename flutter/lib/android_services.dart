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
