import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class _NativeSnapshot extends Struct {
  @Array(252)
  external Array<Uint8> board;

  @Array(8)
  external Array<Int32>
      activeCells;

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

typedef _CreateNative = Pointer<Void> Function(Uint8, Uint8, Uint64);
typedef _CreateDart = Pointer<Void> Function(int, int, int);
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

class GameSnapshot {
  const GameSnapshot({
    required this.board,
    required this.activeCells,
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
  final int level;
  final int lines;
  final int score;
  final bool gameOver;
  final int lastClearedLines;
  final int gravityIntervalMs;
}

class TetrisEngine {
  TetrisEngine({required int level, required int handicap, required int seed}) {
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
    _readSnapshot = library
        .lookupFunction<_SnapshotNative, _SnapshotDart>('tetris_snapshot');
    _game = _create(level, handicap, seed);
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
  late final _SnapshotDart _readSnapshot;
  late final Pointer<Void> _game;
  late final Pointer<_NativeSnapshot> _snapshotPointer;
  bool _disposed = false;

  bool moveLeft() => !_disposed && _move(_game, -1) == 1;
  bool moveRight() => !_disposed && _move(_game, 1) == 1;
  bool rotate() => !_disposed && _rotate(_game) == 1;
  bool tick() => !_disposed && _tick(_game) == 1;

  GameSnapshot snapshot() {
    if (_disposed || _readSnapshot(_game, _snapshotPointer) != 1) {
      throw StateError('No se pudo leer el estado del motor Rust.');
    }
    final native = _snapshotPointer.ref;
    return GameSnapshot(
      board: List<int>.generate(252, (i) => native.board[i]),
      activeCells: List<int>.generate(8, (i) => native.activeCells[i]),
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
