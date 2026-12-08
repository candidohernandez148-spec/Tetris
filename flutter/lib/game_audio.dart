/// Deterministic routing for the game's soundtrack and one-shot effects.
String musicTrackForMode(int mode) => switch (mode) {
  1 => 'a_type_music_v1_1',
  2 => 'b_type_music',
  3 || 4 => 'c_type_music',
  _ => 'a_type_music_v1_0',
};

/// Resolves one-shot sounds from state deltas, not from the previous transient
/// lastClearedLines value (which can remain set until the next gravity tick).
List<String> gameplayAudioEvents({
  required int previousScore,
  required int previousLines,
  required int previousLevel,
  required int score,
  required int lines,
  required int level,
}) {
  final events = <String>[];
  final cleared = (lines - previousLines).clamp(0, 4);
  if (cleared > 0) events.add('line_clear_$cleared');
  if (score > previousScore && cleared == 0) events.add('piece_lock');
  if (level > previousLevel) events.add('level_up');
  return events;
}
