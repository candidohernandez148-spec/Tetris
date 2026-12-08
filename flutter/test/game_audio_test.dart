import 'package:flutter_test/flutter_test.dart';
import 'package:tetris/game_audio.dart';

void main() {
  group('musicTrackForMode', () {
    test('selects the matching soundtrack for each game mode', () {
      expect(musicTrackForMode(0), 'a_type_music_v1_0');
      expect(musicTrackForMode(1), 'a_type_music_v1_1');
      expect(musicTrackForMode(2), 'b_type_music');
      expect(musicTrackForMode(3), 'c_type_music');
      expect(musicTrackForMode(4), 'c_type_music');
    });
  });

  group('gameplayAudioEvents', () {
    test('detects consecutive line clears even when the prior snapshot was not reset', () {
      expect(gameplayAudioEvents(
        previousScore: 120,
        previousLines: 4,
        previousLevel: 1,
        score: 220,
        lines: 5,
        level: 1,
      ), ['line_clear_1']);
      expect(gameplayAudioEvents(
        previousScore: 220,
        previousLines: 5,
        previousLevel: 1,
        score: 420,
        lines: 7,
        level: 1,
      ), ['line_clear_2']);
    });

    test('plays lock sound only when score changes without a line clear', () {
      expect(gameplayAudioEvents(
        previousScore: 0,
        previousLines: 0,
        previousLevel: 1,
        score: 8,
        lines: 0,
        level: 1,
      ), ['piece_lock']);
    });

    test('orders line clear before level-up sound when both happen together', () {
      expect(gameplayAudioEvents(
        previousScore: 500,
        previousLines: 19,
        previousLevel: 1,
        score: 900,
        lines: 20,
        level: 2,
      ), ['line_clear_1', 'level_up']);
    });

    test('does not emit effects when the game state has not changed', () {
      expect(gameplayAudioEvents(
        previousScore: 0,
        previousLines: 0,
        previousLevel: 1,
        score: 0,
        lines: 0,
        level: 1,
      ), isEmpty);
    });
  });
}
