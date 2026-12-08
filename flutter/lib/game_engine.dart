import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class _NativeSnapshot extends Struct {
  @Array(252)
  external Array<Uint8> board;

  @Array(8)
  external Array<Int32> activeCells;
  @Array(8)
  external Array<Int32> ghostCells;
  @Array(5)
  external Array<Uint8> preview;
  @Uint8()
  external int heldPiece;
  @Uint8()
  external int holdUsed;
  @Uint8()
  external int mode;

  @Uint8()
  external int currentPiece;

  @Uint8()
  external int nextPiece;

  @Uint32()
  external int level;

  @Uint32()
  external int lines;

  @Uint64()
  external int score;

  @Uint8()
  external int gameOver;

  @Uint8()
  external int lastClearedLines;

  @Uint32()
  external int gravityIntervalMs;
}

typedef _CreateNative = Pointer<Void> Function(Uint8, Uint8, Uint64, Uint8);
typedef _CreateDart = Pointer<Void> Function(int, int, int, int);
typedef _DestroyNative = Void Function(Pointer<Void>);
typedef _DestroyDart = void Function(Pointer<Void>);
typedef _MoveNative = Uint8 Function(Pointer<Void>, Int8);
typedef _MoveDart = int Function(Pointer<Void>, int);
typedef _ActionNative = Uint8 Function(Pointer<Void>);
typedef _ActionDart = int Function(Pointer<Void>);
typedef _SnapshotNative = Uint8 Function(
  Pointer<Void>,
  Pointer<_NativeSnapshot>,
);
typedef _SnapshotDart = int Function(
  Pointer<Void>,
  Pointer<_NativeSnapshot>,
);
typedef _SaveNative = IntPtr Function(Pointer<Void>, Pointer<Uint8>, IntPtr);
typedef _SaveDart = int Function(Pointer<Void>, Pointer<Uint8>, int);
typedef _RestoreNative = Pointer<Void> Function(Pointer<Uint8>, IntPtr);
typedef _RestoreDart = Pointer<Void> Function(Pointer<Uint8>, int);

class GameSnapshot {
  const GameSnapshot({
    required this.board,
    required this.activeCells,
    required this.ghostCells,
    required this.preview,
    required this.heldPiece,
    required this.holdUsed,
    required this.mode,
    required this.currentPiece,
    required this.nextPiece,
    required this.level,
    required this.lines,
    required this.score,
    required this.gameOver,
    required this.lastClearedLines,
    required this.gravityIntervalMs,
  });

  final List<int> board;
  final List<int> activeCells;
  final int currentPiece;
  final int nextPiece;
  final List<int> preview;
  final List<int> ghostCells;
  final int heldPiece;
  final bool holdUsed;
  final int mode;
  final int level;
  final int lines;
  final int score;
  final bool gameOver;
  final int lastClearedLines;
  final int gravityIntervalMs;
}

class TetrisEngine {
  TetrisEngine({required int level, required int handicap, required int seed, int mode = 0, List<int>? savedState}) {
    if (!Platform.isAndroid) {
      throw UnsupportedError('El motor nativo está preparado para Android.');
    }
    final library = DynamicLibrary.open('libtetris_engine.so');
    _create = library.lookupFunction<_CreateNative, _CreateDart>('tetris_create');
    _destroy =
        library.lookupFunction<_DestroyNative, _DestroyDart>('tetris_destroy');
    _move = library.lookupFunction<_MoveNative, _MoveDart>('tetris_move');
    _rotate =
        library.lookupFunction<_ActionNative, _ActionDart>('tetris_rotate');
    _tick = library.lookupFunction<_ActionNative, _ActionDart>('tetris_tick');
    _hold = library.lookupFunction<_ActionNative, _ActionDart>('tetris_hold');
    _hardDrop = library.lookupFunction<_ActionNative, _ActionDart>('tetris_hard_drop');
    _readSnapshot = library
        .lookupFunction<_SnapshotNative, _SnapshotDart>('tetris_snapshot');
    _save = library.lookupFunction<_SaveNative, _SaveDart>('tetris_save');
    _restore = library.lookupFunction<_RestoreNative, _RestoreDart>('tetris_restore');
    if (savedState != null && savedState.isNotEmpty) {
      final bytes = calloc<Uint8>(savedState.length);
      try {
        for (var i = 0; i < savedState.length; i++) {
          bytes[i] = savedState[i];
        }
        _game = _restore(bytes, savedState.length);
      } finally {
        calloc.free(bytes);
      }
    } else {
      _game = _create(level, handicap, seed, mode);
    }
    if (_game == nullptr) {
      throw StateError('No se pudo crear el motor Rust.');
    }
    _snapshotPointer = calloc<_NativeSnapshot>();
  }

  late final _CreateDart _create;
  late final _DestroyDart _destroy;
  late final _MoveDart _move;
  late final _ActionDart _rotate;
  late final _ActionDart _tick;
  late final _ActionDart _hold;
  late final _ActionDart _hardDrop;
  late final _SnapshotDart _readSnapshot;
  late final _SaveDart _save;
  late final _RestoreDart _restore;
  late final Pointer<Void> _game;
  late final Pointer<_NativeSnapshot> _snapshotPointer;
  bool _disposed = false;

  bool moveLeft() => !_disposed && _move(_game, -1) == 1;
  bool moveRight() => !_disposed && _move(_game, 1) == 1;
  bool rotate() => !_disposed && _rotate(_game) == 1;
  bool tick() => !_disposed && _tick(_game) == 1;
  bool hold() => !_disposed && _hold(_game) == 1;
  bool hardDrop() => !_disposed && _hardDrop(_game) == 1;

  List<int> saveState() {
    if (_disposed) throw StateError('El motor ya fue liberado.');
    final buffer = calloc<Uint8>(384);
    try {
      final length = _save(_game, buffer, 384);
      if (length <= 0 || length > 384) {
        throw StateError('No se pudo guardar la partida.');
      }
      return List<int>.generate(length, (i) => buffer[i]);
    } finally {
      calloc.free(buffer);
    }
  }

  GameSnapshot snapshot() {
    if (_disposed || _readSnapshot(_game, _snapshotPointer) != 1) {
      throw StateError('No se pudo leer el estado del motor Rust.');
    }
    final native = _snapshotPointer.ref;
    return GameSnapshot(
      board: List<int>.generate(252, (i) => native.board[i]),
      activeCells: List<int>.generate(8, (i) => native.activeCells[i]),
      ghostCells: List<int>.generate(8, (i) => native.ghostCells[i]),
      preview: List<int>.generate(5, (i) => native.preview[i]),
      heldPiece: native.heldPiece,
      holdUsed: native.holdUsed != 0,
      mode: native.mode,
      currentPiece: native.currentPiece,
      nextPiece: native.nextPiece,
      level: native.level,
      lines: native.lines,
      score: native.score,
      gameOver: native.gameOver != 0,
      lastClearedLines: native.lastClearedLines,
      gravityIntervalMs: native.gravityIntervalMs,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _destroy(_game);
    calloc.free(_snapshotPointer);
  }
}
