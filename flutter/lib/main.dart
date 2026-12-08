// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'game_engine.dart';
import 'android_services.dart';
import 'game_outcome.dart';
import 'game_audio.dart';

void main() {
  runApp(const TetrisApp());
}

class TetrisApp extends StatelessWidget {
  const TetrisApp({super.key});

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xFF8DB9B2);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tetris',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B1016),
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: Color(0xFFC2A6D8),
          surface: Color(0xFF141D26),
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2),
          titleLarge: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      home: const SetupScreen(),
    );
  }
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  double _level = 1;
  double _handicap = 0;
  int _mode = 0;
  List<int>? _savedGame;
  bool _checkingSave = true;
  String? _audioWarning;

  Future<void> _checkAudioResources() async {
    final status = await AndroidServices.getAudioStatus();
    if (!mounted) return;
    final count = (status['count'] as num?)?.toInt() ?? 0;
    final missing = (status['missing'] as List<dynamic>? ?? const [])
        .map((track) => track.toString())
        .toList();
    if (status['complete'] != true) {
      final detail = missing.isEmpty ? 'no se pudo verificar el paquete' : 'faltan: ${missing.join(', ')}';
      setState(() => _audioWarning =
          'Audio incompleto ($count de 18 pistas; $detail). Coloca Tetris_audio_integracion.zip en la raíz del repositorio y ejecuta bash flutter/tooling/bootstrap_android.sh.');
    }
  }

  Future<void> _refreshSavedGame() async {
    try {
      final state = await AndroidServices.loadGame();
      if (mounted) setState(() => _savedGame = state);
    } catch (_) {
      if (mounted) setState(() => _savedGame = null);
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(AndroidServices.playMusic('title_screen'));
    unawaited(_checkAudioResources());
    AndroidServices.loadGame().then((state) {
      if (!mounted) return;
      setState(() {
        _savedGame = state;
        _checkingSave = false;
      });
    }).catchError((_) {
      if (mounted) setState(() => _checkingSave = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.grid_4x4_rounded, size: 54, color: Color(0xFF8DB9B2)),
                  const SizedBox(height: 18),
                  Text('TETRIS', textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text('El clásico reconstruido desde sus reglas originales',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white60)),
                  const SizedBox(height: 24),
                  if (_audioWarning != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A2B19),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFB98A49)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.volume_off_rounded, color: Color(0xFFFFC979)),
                          const SizedBox(width: 10),
                          Expanded(child: Text(_audioWarning!, style: const TextStyle(fontSize: 12))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  _SettingTile(
                    title: 'Nivel inicial',
                    value: _level.round().toString(),
                    child: Slider(
                      value: _level,
                      min: 1,
                      max: 10,
                      divisions: 9,
                      label: _level.round().toString(),
                      onChanged: (value) => setState(() => _level = value),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SettingTile(
                    title: 'Handicap',
                    value: _handicap.round().toString(),
                    child: Slider(
                      value: _handicap,
                      min: 0,
                      max: 9,
                      divisions: 9,
                      label: _handicap.round().toString(),
                      onChanged: (value) => setState(() => _handicap = value),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SettingTile(
                    title: 'Modo de juego',
                    value: const ['Maratón', 'Clásico', 'Carrera · 40 líneas', 'Supervivencia', 'Turbo'][_mode],
                    child: DropdownButtonFormField<int>(
                      value: _mode,
                      isExpanded: true,
                      decoration: const InputDecoration(border: InputBorder.none, contentPadding: EdgeInsets.zero),
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Maratón', maxLines: 1, overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 1, child: Text('Clásico', maxLines: 1, overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 2, child: Text('Carrera · 40 líneas', maxLines: 1, overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 3, child: Text('Supervivencia', maxLines: 1, overflow: TextOverflow.ellipsis)),
                        DropdownMenuItem(value: 4, child: Text('Turbo', maxLines: 1, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _mode = value);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      await AndroidServices.clearGame();
                      if (!mounted) return;
                      setState(() => _savedGame = null);
                      await navigator.push(MaterialPageRoute(
                        builder: (_) => GameScreen(
                          level: _level.round(),
                          handicap: _handicap.round(),
                          mode: _mode,
                        ),
                      ));
                      await AndroidServices.playMusic('title_screen');
                      await _refreshSavedGame();
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('NUEVA PARTIDA'),
                  ),
                  if (_checkingSave) ...[
                    const SizedBox(height: 12),
                    const Center(child: CircularProgressIndicator()),
                  ] else if (_savedGame != null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: () async {
                        final state = _savedGame;
                        if (state == null) return;
                        await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => GameScreen(
                            level: _level.round(),
                            handicap: _handicap.round(),
                            savedState: state,
                          ),
                        ));
                        await AndroidServices.playMusic('title_screen');
                        await _refreshSavedGame();
                      },
                      icon: const Icon(Icons.restore_rounded),
                      label: const Text('CONTINUAR PARTIDA'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const HallOfFameScreen()),
                      );
                      if (context.mounted) {
                        await AndroidServices.playMusic('title_screen');
                      }
                    },
                    icon: const Icon(Icons.emoji_events_outlined),
                    label: const Text('HALL OF FAME'),
                  ),
                ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({required this.title, required this.value, required this.child});

  final String title;
  final String value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF141D26),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text(value, style: const TextStyle(color: Color(0xFF8DB9B2), fontWeight: FontWeight.w700)),
            ]),
            child,
          ],
        ),
      ),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level, required this.handicap, this.mode = 0, this.savedState});

  final int level;
  final int handicap;
  final int mode;
  final List<int>? savedState;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  TetrisEngine? _engine;
  GameSnapshot? _snapshot;
  Timer? _timer;
  DateTime _lastDrop = DateTime.now();
  bool _paused = false;
  bool _manualPaused = false;
  bool _lifecyclePaused = false;
  bool _soundEnabled = true;
  bool _recordCheckStarted = false;
  bool _victoryPlayed = false;
  bool _allowPop = false;
  bool _exiting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(AndroidServices.isSoundEnabled().then((enabled) {
      if (!mounted) return;
      setState(() => _soundEnabled = enabled);
      if (enabled) unawaited(AndroidServices.playMusic(_musicForMode(_snapshot?.mode ?? widget.mode)));
    }));
    try {
      _engine = TetrisEngine(
        level: widget.level,
        handicap: widget.handicap,
        seed: DateTime.now().microsecondsSinceEpoch,
        mode: widget.mode,
        savedState: widget.savedState,
      );
      _refresh();
      if (_soundEnabled && _snapshot?.gameOver != true) {
        unawaited(AndroidServices.playMusic(_musicForMode(_snapshot?.mode ?? widget.mode)));
      }
      _timer = Timer.periodic(const Duration(milliseconds: 16), _onFrame);
    } catch (error) {
      _error = error.toString();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _lifecyclePaused = true;
      _paused = true;
      unawaited(_saveGame());
      unawaited(AndroidServices.pauseMusic());
    } else {
      _lifecyclePaused = false;
      final remainPaused = _manualPaused;
      if (mounted) setState(() => _paused = remainPaused);
      if (!remainPaused &&
          _soundEnabled &&
          !_victoryPlayed &&
          _snapshot?.gameOver != true) {
        unawaited(AndroidServices.resumeMusic());
      }
    }
  }

  String _musicForMode(int mode) => musicTrackForMode(mode);

  void _onFrame(Timer timer) {
    if (_paused || _snapshot == null || _snapshot!.gameOver) return;
    final now = DateTime.now();
    if (now.difference(_lastDrop).inMilliseconds >= _snapshot!.gravityIntervalMs) {
      _lastDrop = now;
      _engine?.tick();
      _refresh();
      unawaited(_saveGame());
    }
  }

  void _refresh() {
    final engine = _engine;
    if (engine == null || !mounted) return;
    final previous = _snapshot;
    final next = engine.snapshot();
    setState(() => _snapshot = next);
    if (previous != null) {
      final audioEvents = gameplayAudioEvents(
        previousScore: previous.score,
        previousLines: previous.lines,
        previousLevel: previous.level,
        score: next.score,
        lines: next.lines,
        level: next.level,
      );
      for (final event in audioEvents) {
        if (_soundEnabled) unawaited(AndroidServices.playEffect(event));
        if (event.startsWith('line_clear_')) unawaited(AndroidServices.vibrate());
      }
    }
    final raceWon = isRaceVictory(mode: next.mode, lines: next.lines);
    final reachedRaceGoal = raceWon &&
        previous != null &&
        !isRaceVictory(mode: previous.mode, lines: previous.lines);
    if (raceWon && !_victoryPlayed) {
      _victoryPlayed = true;
      _paused = true;
      if (mounted) setState(() => _paused = true);
      if (reachedRaceGoal) {
        unawaited(AndroidServices.stopMusic());
        if (_soundEnabled) unawaited(AndroidServices.playJingle('stage_clear'));
      }
    }
    final gameEnded = next.gameOver &&
        (previous == null || !previous.gameOver);
    if (gameEnded) {
      // El motor marca game_over al alcanzar 40 líneas; en Carrera eso es victoria.
      if (!raceWon) {
        unawaited(AndroidServices.stopMusic());
        if (_soundEnabled) unawaited(AndroidServices.playJingle('game_over'));
      }
      unawaited(AndroidServices.clearGame());
    }
    // En Carrera, el motor usa gameOver para detenerse al llegar a 40 líneas.
    // No debe abrir el diálogo de derrota/récord al completar el objetivo.
    if (shouldPromptGameOver(gameOver: next.gameOver, raceVictory: raceWon) &&
        !_recordCheckStarted) {
      _recordCheckStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_handleGameOver(next));
      });
    }
  }

  void _act(String sound, bool Function() action) {
    if (_paused || _victoryPlayed || _snapshot?.gameOver == true) return;
    final changed = action();
    if (changed) {
      if (_soundEnabled) unawaited(AndroidServices.playEffect(sound));
      unawaited(AndroidServices.vibrate());
    }
    _refresh();
    unawaited(_saveGame());
  }

  Future<void> _saveGame() async {
    final engine = _engine;
    final state = _snapshot;
    if (engine == null || state == null || state.gameOver) return;
    try {
      await AndroidServices.saveGame(engine.saveState());
    } catch (_) {
      // El juego permanece jugable aunque el almacenamiento local falle.
    }
  }

  void _togglePause() {
    if (_victoryPlayed || _snapshot?.gameOver == true) return;
    _manualPaused = !_manualPaused;
    final pause = _manualPaused || _lifecyclePaused;
    setState(() => _paused = pause);
    if (pause) {
      unawaited(AndroidServices.pauseMusic());
      if (_soundEnabled) unawaited(AndroidServices.playEffect('pause'));
    } else {
      if (_soundEnabled) {
        unawaited(AndroidServices.playEffect('resume'));
        unawaited(AndroidServices.resumeMusic());
      }
    }
  }

  Future<void> _returnToMenu() async {
    if (_exiting) return;
    _exiting = true;
    _timer?.cancel();
    if (mounted) setState(() => _paused = true);
    await _saveGame();
    await AndroidServices.stopMusic();
    if (!mounted) return;
    setState(() => _allowPop = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _handleGameOver(GameSnapshot state) async {
    if (!mounted || state.score <= 0) return;
    final records = await AndroidServices.loadRecords();
    if (!mounted) return;
    final scores = records
        .map((record) => (record['score'] as num?)?.toInt() ?? 0)
        .toList();
    final lowest = scores.isEmpty ? 0 : scores.reduce((a, b) => a < b ? a : b);
    if (records.length >= 7 && state.score <= lowest) return;

    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      useSafeArea: true,
      builder: (_) => const _NewRecordDialog(),
    );
    if (name != null && name.trim().isNotEmpty) {
      await AndroidServices.saveRecord(
        name: name.trim(),
        score: state.score,
        level: state.level,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _engine?.dispose();
    unawaited(AndroidServices.stopMusic());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tetris')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('No se pudo iniciar el motor Rust.\n\n$_error',
                textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final state = _snapshot;
    if (state == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_exiting) unawaited(_returnToMenu());
      },
      child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('TETRIS'),
        actions: [
          IconButton(
            tooltip: _soundEnabled ? 'Desactivar sonido' : 'Activar sonido',
            onPressed: () {
              setState(() => _soundEnabled = !_soundEnabled);
              unawaited(AndroidServices.setSoundEnabled(_soundEnabled));
              if (_soundEnabled && !_victoryPlayed && !state.gameOver) {
                if (_paused) {
                  unawaited(AndroidServices.resumeMusic());
                } else {
                  unawaited(AndroidServices.playMusic(_musicForMode(state.mode)));
                }
              } else if (!_soundEnabled) {
                unawaited(AndroidServices.stopMusic());
              }
            },
            icon: Icon(_soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded),
          ),
          IconButton(
            tooltip: 'Volver al menú principal',
            onPressed: _returnToMenu,
            icon: const Icon(Icons.home_rounded),
          ),
          IconButton(
            tooltip: _paused ? 'Continuar' : 'Pausar',
            onPressed: (_victoryPlayed || state.gameOver) ? null : _togglePause,
            icon: Icon(_paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(children: [
                _Stat(label: 'PUNTOS', value: state.score.toString()),
                _Stat(label: 'LÍNEAS', value: state.lines.toString()),
                _Stat(label: 'NIVEL', value: state.level.toString()),
                _Stat(label: 'MODO', value: const ['MARATÓN', 'CLÁSICO', 'CARRERA', 'SUPERV.', 'TURBO'][state.mode.clamp(0, 4).toInt()]),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('PROGRESO AL NIVEL ${state.level + 1}', style: const TextStyle(fontSize: 10, letterSpacing: 1, color: Colors.white70)),
                      Text('${20 - (state.lines % 20)} líneas restantes', style: const TextStyle(fontSize: 10, color: Colors.white54)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (state.lines % 20) / 20,
                      minHeight: 5,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF8DB9B2)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(children: [
                Expanded(child: _PiecePreview(title: 'RETENER · HOLD', piece: state.heldPiece, subtitle: state.holdUsed ? 'Ya utilizado' : 'Disponible')),
                const SizedBox(width: 10),
                Expanded(child: _QueuePreview(pieces: state.preview)),
              ]),
            ),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 12 / 21,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: CustomPaint(
                      painter: _BoardPainter(state.board, state.ghostCells),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
            if (_paused || state.gameOver)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _victoryPlayed ? '¡VICTORIA!' : (state.gameOver ? 'FIN DE PARTIDA' : 'PAUSA'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF8DB9B2)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _Control(icon: Icons.swap_horiz_rounded, label: 'RETENER', onPressed: () => _act('hold', () => _engine!.hold())),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _Control(icon: Icons.arrow_left_rounded, label: 'IZQ.', onPressed: () => _act('move', () => _engine!.moveLeft())),
                  _Control(icon: Icons.rotate_right_rounded, label: 'GIRAR', onPressed: () => _act('rotate', () => _engine!.rotate())),
                  _Control(icon: Icons.arrow_downward_rounded, label: 'BAJAR', onPressed: () => _act('soft_drop', () => _engine!.tick())),
                  _Control(icon: Icons.vertical_align_bottom_rounded, label: 'CAÍDA', onPressed: () => _act('hard_drop', () => _engine!.hardDrop())),
                  _Control(icon: Icons.arrow_right_rounded, label: 'DER.', onPressed: () => _act('move', () => _engine!.moveRight())),
                ],
              ),
            ),
            if (state.gameOver || _victoryPlayed)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: FilledButton(
                  onPressed: _returnToMenu,
                  child: const Text('VOLVER AL MENÚ'),
                ),
              ),
          ],
        ),
      ),
    ));
  }
}



class _NewRecordDialog extends StatefulWidget {
  const _NewRecordDialog();

  @override
  State<_NewRecordDialog> createState() => _NewRecordDialogState();
}

class _NewRecordDialogState extends State<_NewRecordDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        title: const Text('NUEVO RÉCORD'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 12,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => Navigator.of(context).pop(_controller.text),
            decoration: const InputDecoration(labelText: 'Tu nombre'),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: const Text('GUARDAR'),
          ),
        ],
      );
}

class _PiecePreview extends StatelessWidget {
  const _PiecePreview({required this.title, required this.piece, required this.subtitle});
  final String title;
  final int piece;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
    height: 62, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFF141D26), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
    child: Row(children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(title, style: const TextStyle(fontSize: 9, color: Colors.white54, letterSpacing: 1)),
        Text(subtitle, style: const TextStyle(fontSize: 10, color: Colors.white38)),
      ]),
      const Spacer(),
      _PieceChip(piece: piece),
    ]),
  );
}

class _QueuePreview extends StatelessWidget {
  const _QueuePreview({required this.pieces});
  final List<int> pieces;
  @override
  Widget build(BuildContext context) => Container(
    height: 62, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(color: const Color(0xFF141D26), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white10)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('PRÓXIMAS', style: TextStyle(fontSize: 9, color: Colors.white54, letterSpacing: 1)),
      const Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: pieces.map((p) => _PieceChip(piece: p, compact: true)).toList()),
    ]),
  );
}

class _PieceChip extends StatelessWidget {
  const _PieceChip({required this.piece, this.compact = false});
  final int piece;
  final bool compact;
  static const colors = [Color(0xFF26333D), Color(0xFF7FA9B8), Color(0xFFB58DBB), Color(0xFF8FBDA6), Color(0xFFC7A875), Color(0xFF879BCB), Color(0xFFB77F83), Color(0xFF8DB9B2)];
  @override
  Widget build(BuildContext context) => Container(
    width: compact ? 20 : 32, height: compact ? 20 : 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: colors[piece.clamp(0, 7).toInt()], borderRadius: BorderRadius.circular(5)),
    child: Text(piece == 0 ? '—' : '■', style: TextStyle(fontSize: compact ? 10 : 17, color: Colors.white.withOpacity(.9))),
  );
}

class HallOfFameScreen extends StatefulWidget {
  const HallOfFameScreen({super.key});

  @override
  State<HallOfFameScreen> createState() => _HallOfFameScreenState();
}

class _HallOfFameScreenState extends State<HallOfFameScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(AndroidServices.playMusic('ranking'));
  }

  @override
  void dispose() {
    unawaited(AndroidServices.stopMusic());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HALL OF FAME')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: AndroidServices.loadRecords(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final records = snapshot.data ?? const <Map<String, dynamic>>[];
          if (records.isEmpty) {
            return const Center(
              child: Text('Todavía no hay récords guardados.'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: records.length,
            separatorBuilder: (_, __) => const Divider(color: Colors.white12),
            itemBuilder: (context, index) {
              final record = records[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF1C2B34),
                  child: Text('${index + 1}'),
                ),
                title: Text(record['name']?.toString() ?? 'PLAYER'),
                subtitle: Text('Nivel ${record['level'] ?? 1}'),
                trailing: Text(
                  (record['score'] ?? 0).toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 10, color: Colors.white54, letterSpacing: 1)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ],
        ),
      );
}

class _Control extends StatelessWidget {
  const _Control({required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          SizedBox(
            width: 58,
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: const Color(0xFF1C2B34),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: onPressed,
              child: Icon(icon, size: 27),
            ),
          ),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(fontSize: 9, color: Colors.white54)),
        ],
      );
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.cells, this.ghostCells);
  final List<int> cells;
  final List<int> ghostCells;

  static const _colors = <Color>[
    Color(0xFF18232D),
    Color(0xFF7FA9B8),
    Color(0xFFB58DBB),
    Color(0xFF8FBDA6),
    Color(0xFFC7A875),
    Color(0xFF879BCB),
    Color(0xFFB77F83),
    Color(0xFF8DB9B2),
    Color(0xFF687681),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / 12;
    final cellHeight = size.height / 21;
    final gap = 1.3;
    final paint = Paint()..style = PaintingStyle.fill;

    for (var y = 0; y < 21; y++) {
      for (var x = 0; x < 12; x++) {
        final value = cells[y * 12 + x];
        final isGhost = value == 0 && List.generate(4, (i) => ghostCells[i * 2] == x && ghostCells[i * 2 + 1] == y).any((v) => v);
        paint.color = value == 0 ? const Color(0xFF111923) : _colors[value.clamp(1, 8).toInt()];
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x * cellWidth + gap,
            y * cellHeight + gap,
            cellWidth - gap * 2,
            cellHeight - gap * 2,
          ),
          const Radius.circular(3),
        );
        canvas.drawRRect(rect, paint);
        if (isGhost) {
          paint
            ..color = const Color(0xFF8DB9B2).withOpacity(0.42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
          canvas.drawRRect(rect, paint);
          paint.style = PaintingStyle.fill;
        }
        if (value != 0) {
          paint.color = Colors.white.withOpacity(0.12);
          canvas.drawRRect(rect, paint..style = PaintingStyle.stroke..strokeWidth = 1);
          paint.style = PaintingStyle.fill;
        }
      }
    }
    paint
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => oldDelegate.cells != cells || oldDelegate.ghostCells != ghostCells;
}
