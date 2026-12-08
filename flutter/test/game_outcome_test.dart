import 'package:flutter_test/flutter_test.dart';
import 'package:tetris/game_outcome.dart';

void main() {
  group('isRaceVictory', () {
    test('Race mode is not complete at 39 lines', () {
      expect(isRaceVictory(mode: 2, lines: 39), isFalse);
    });

    test('Race mode is complete at exactly 40 lines', () {
      expect(isRaceVictory(mode: 2, lines: 40), isTrue);
    });

    test('Race mode remains complete above 40 lines', () {
      expect(isRaceVictory(mode: 2, lines: 41), isTrue);
    });

    test('Other modes do not become race victories at 40 lines', () {
      for (var mode = 0; mode <= 4; mode++) {
        if (mode == 2) continue;
        expect(isRaceVictory(mode: mode, lines: 40), isFalse);
      }
    });
  });
}


  group('shouldPromptGameOver', () {
    test('does not prompt after a race victory', () {
      expect(shouldPromptGameOver(gameOver: true, raceVictory: true), isFalse);
    });

    test('prompts for a normal game over', () {
      expect(shouldPromptGameOver(gameOver: true, raceVictory: false), isTrue);
    });

    test('does not prompt while the game is active', () {
      expect(shouldPromptGameOver(gameOver: false, raceVictory: false), isFalse);
    });
  });
