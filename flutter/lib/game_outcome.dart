/// Reglas de finalización que distinguen la meta de Carrera del game-over genérico
/// que el motor Rust usa para detener la partida al completar 40 líneas.
bool isRaceVictory({required int mode, required int lines}) =>
    mode == 2 && lines >= 40;


/// Evita tratar la meta de Carrera como una derrota y abrir el diálogo de récord.
bool shouldPromptGameOver({required bool gameOver, required bool raceVictory}) =>
    gameOver && !raceVictory;
