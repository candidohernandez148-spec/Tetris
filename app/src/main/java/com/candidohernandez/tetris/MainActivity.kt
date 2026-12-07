package com.candidohernandez.tetris

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.delay
import kotlin.random.Random

private const val COLS = 10
private const val ROWS = 20

private val palette = listOf(
    Color(0xFF38D9E6), Color(0xFF477BFF), Color(0xFFFFA33B),
    Color(0xFFFFD84D), Color(0xFF50D890), Color(0xFFB56BEE),
    Color(0xFFFF6482)
)
private val shapes = listOf(
    listOf("1111"),
    listOf("100", "111"),
    listOf("001", "111"),
    listOf("11", "11"),
    listOf("011", "110"),
    listOf("010", "111"),
    listOf("110", "011")
)

private data class Piece(val type: Int, val rotation: Int = 0, val x: Int = 3, val y: Int = 0) {
    fun cells(): List<Pair<Int, Int>> {
        var matrix = shapes[type].map { it.toCharArray().map { c -> c == '1' } }
        repeat(rotation % 4) {
            val h = matrix.size
            val w = matrix.first().size
            matrix = List(w) { row -> List(h) { col -> matrix[h - 1 - col][row] } }
        }
        return buildList {
            matrix.forEachIndexed { row, line ->
                line.forEachIndexed { col, filled ->
                    if (filled) add(x + col to y + row)
                }
            }
        }
    }
}

private data class GameState(
    val board: List<List<Int>> = List(ROWS) { List(COLS) { -1 } },
    val active: Piece = Piece(Random.nextInt(shapes.size)),
    val next: Int = Random.nextInt(shapes.size),
    val score: Int = 0,
    val lines: Int = 0,
    val level: Int = 1,
    val playing: Boolean = false,
    val over: Boolean = false
)

private fun valid(board: List<List<Int>>, piece: Piece): Boolean =
    piece.cells().all { (x, y) ->
        x in 0 until COLS && y < ROWS && (y < 0 || board[y][x] == -1)
    }

private fun spawn(state: GameState): GameState {
    val piece = Piece(state.next)
    val nextState = state.copy(active = piece, next = Random.nextInt(shapes.size))
    return if (valid(nextState.board, piece)) nextState else nextState.copy(playing = false, over = true)
}

private fun lock(state: GameState): GameState {
    val mutable = state.board.map { it.toMutableList() }
    state.active.cells().forEach { (x, y) -> if (y in 0 until ROWS && x in 0 until COLS) mutable[y][x] = state.active.type }
    val remaining = mutable.filter { row -> row.any { it == -1 } }
    val cleared = ROWS - remaining.size
    val newBoard = List(cleared) { MutableList(COLS) { -1 } } + remaining
    val totalLines = state.lines + cleared
    val points = when (cleared) { 1 -> 100; 2 -> 300; 3 -> 500; 4 -> 800; else -> 0 }
    return spawn(state.copy(
        board = newBoard,
        score = state.score + points * state.level,
        lines = totalLines,
        level = totalLines / 10 + 1
    ))
}

private fun tick(state: GameState): GameState {
    if (!state.playing || state.over) return state
    val down = state.active.copy(y = state.active.y + 1)
    return if (valid(state.board, down)) state.copy(active = down) else lock(state)
}

private fun move(state: GameState, dx: Int, dy: Int): GameState {
    if (!state.playing || state.over) return state
    val moved = state.active.copy(x = state.active.x + dx, y = state.active.y + dy)
    if (valid(state.board, moved)) return state.copy(active = moved, score = state.score + if (dy > 0) 1 else 0)
    return if (dy > 0) lock(state) else state
}

private fun rotate(state: GameState): GameState {
    if (!state.playing || state.over) return state
    val rotated = state.active.copy(rotation = (state.active.rotation + 1) % 4)
    if (valid(state.board, rotated)) return state.copy(active = rotated)
    for (kick in listOf(-1, 1, -2, 2)) {
        val shifted = rotated.copy(x = rotated.x + kick)
        if (valid(state.board, shifted)) return state.copy(active = shifted)
    }
    return state
}

private fun hardDrop(state: GameState): GameState {
    if (!state.playing || state.over) return state
    var current = state.active
    var distance = 0
    while (valid(state.board, current.copy(y = current.y + 1))) {
        current = current.copy(y = current.y + 1)
        distance++
    }
    return lock(state.copy(active = current, score = state.score + distance * 2))
}

private fun newGame() = GameState(playing = true)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = android.graphics.Color.rgb(9, 13, 25)
        window.navigationBarColor = android.graphics.Color.rgb(9, 13, 25)
        setContent { TetrisApp() }
    }
}

@Composable
private fun TetrisApp() {
    var game by remember { mutableStateOf(newGame()) }
    val context = LocalContext.current
    val preferences = remember { context.getSharedPreferences("tetris_scores", android.content.Context.MODE_PRIVATE) }
    var bestScore by remember { mutableIntStateOf(preferences.getInt("best_score", 0)) }
    LaunchedEffect(game.score) {
        if (game.score > bestScore) {
            bestScore = game.score
            preferences.edit().putInt("best_score", bestScore).apply()
        }
    }
    val background = Color(0xFF090D19)
    LaunchedEffect(game.playing, game.over, game.level) {
        while (game.playing && !game.over) {
            delay((650L - (game.level - 1) * 45L).coerceAtLeast(100L))
            game = tick(game)
        }
    }

    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Color(0xFF66E3EA),
            secondary = Color(0xFF9A83FF),
            background = background,
            surface = Color(0xFF151C2D)
        )
    ) {
        Column(
            modifier = Modifier.fillMaxSize().background(background).padding(horizontal = 16.dp, vertical = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("TETRIS", color = Color.White, fontSize = 30.sp, fontWeight = FontWeight.Black, letterSpacing = 3.sp)
                    Text("CLÁSICO · BLOQUES · RETO", color = Color(0xFF8B96AE), fontSize = 10.sp, letterSpacing = 1.5.sp)
                }
                Surface(color = Color(0xFF17243A), shape = RoundedCornerShape(14.dp)) {
                    Text("NIVEL ${game.level}", color = Color(0xFF66E3EA), fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp))
                }
            }
            Spacer(Modifier.height(14.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                StatCard("PUNTOS", game.score.toString(), Modifier.weight(1f))
                StatCard("LÍNEAS", game.lines.toString(), Modifier.weight(1f))
                StatCard("RÉCORD", bestScore.toString(), Modifier.weight(1f))
            }
            Spacer(Modifier.height(14.dp))
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                BoardView(game, Modifier.fillMaxHeight().fillMaxWidth())
                if (!game.playing || game.over) {
                    Surface(color = Color(0xEE10182A), shape = RoundedCornerShape(20.dp)) {
                        Column(Modifier.padding(22.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(if (game.over) "FIN DE PARTIDA" else "LISTO PARA JUGAR", color = Color.White, fontWeight = FontWeight.Black, fontSize = 20.sp)
                            Spacer(Modifier.height(8.dp))
                            Text(if (game.over) "Puntuación: ${game.score}" else "Despeja líneas y supera tu récord", color = Color(0xFFAAB5CB), fontSize = 13.sp)
                            Spacer(Modifier.height(14.dp))
                            Button(onClick = { game = newGame() }) { Text(if (game.over) "VOLVER A JUGAR" else "EMPEZAR") }
                        }
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("SIGUIENTE", color = Color(0xFF8B96AE), fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp)
                TextButton(onClick = { game = if (game.playing) game.copy(playing = false) else if (!game.over) game.copy(playing = true) else newGame() }) {
                    Text(if (game.playing) "PAUSAR" else "CONTINUAR")
                }
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                NextPiece(game.next, Modifier.weight(1f).height(54.dp))
                Spacer(Modifier.width(10.dp))
                Button(onClick = { game = hardDrop(game) }, enabled = game.playing, shape = RoundedCornerShape(14.dp)) { Text("CAÍDA") }
            }
            Spacer(Modifier.height(12.dp))
            Controls(
                enabled = game.playing,
                left = { game = move(game, -1, 0) },
                right = { game = move(game, 1, 0) },
                down = { game = move(game, 0, 1) },
                rotate = { game = rotate(game) }
            )
            Spacer(Modifier.height(8.dp))
        }
    }
}

@Composable
private fun StatCard(label: String, value: String, modifier: Modifier = Modifier) {
    Surface(modifier, color = Color(0xFF151C2D), shape = RoundedCornerShape(14.dp)) {
        Column(Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
            Text(label, color = Color(0xFF8995AD), fontSize = 9.sp, letterSpacing = 1.sp, fontWeight = FontWeight.Bold)
            Text(value, color = Color.White, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun BoardView(game: GameState, modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val cell = minOf(size.width / COLS, size.height / ROWS)
        val left = (size.width - cell * COLS) / 2f
        val top = (size.height - cell * ROWS) / 2f
        drawRoundRect(Color(0xFF111A2B), Offset(left - 3f, top - 3f), Size(cell * COLS + 6f, cell * ROWS + 6f), androidx.compose.ui.geometry.CornerRadius(12f))
        for (y in 0 until ROWS) for (x in 0 until COLS) {
            val value = game.board[y][x]
            val color = if (value >= 0) palette[value] else Color(0xFF1B263B)
            drawRoundRect(color, Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), androidx.compose.ui.geometry.CornerRadius(cell * 0.13f))
            if (value >= 0) drawRoundRect(Color.White.copy(alpha = 0.18f), Offset(left + x * cell + 2f, top + y * cell + 2f), Size(cell - 4f, cell * 0.20f), androidx.compose.ui.geometry.CornerRadius(cell * 0.1f))
        }
        game.active.cells().forEach { (x, y) ->
            if (x in 0 until COLS && y in 0 until ROWS) {
                val color = palette[game.active.type]
                drawRoundRect(color, Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), androidx.compose.ui.geometry.CornerRadius(cell * 0.13f))
                drawRoundRect(Color.White.copy(alpha = 0.2f), Offset(left + x * cell + 2f, top + y * cell + 2f), Size(cell - 4f, cell * 0.2f), androidx.compose.ui.geometry.CornerRadius(cell * 0.1f))
            }
        }
    }
}

@Composable
private fun NextPiece(type: Int, modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val matrix = shapes[type]
        val cell = minOf(size.width / 5f, size.height / 3f)
        val width = matrix.first().length * cell
        val height = matrix.size * cell
        val left = (size.width - width) / 2f
        val top = (size.height - height) / 2f
        matrix.forEachIndexed { y, row ->
            row.forEachIndexed { x, char ->
                if (char == '1') drawRoundRect(palette[type], Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), androidx.compose.ui.geometry.CornerRadius(4f))
            }
        }
    }
}

@Composable
private fun Controls(enabled: Boolean, left: () -> Unit, right: () -> Unit, down: () -> Unit, rotate: () -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(9.dp)) {
        ControlButton("←", enabled, Modifier.weight(1f), left)
        ControlButton("↓", enabled, Modifier.weight(1f), down)
        ControlButton("→", enabled, Modifier.weight(1f), right)
        ControlButton("↻", enabled, Modifier.weight(1f), rotate, accent = true)
    }
}

@Composable
private fun ControlButton(label: String, enabled: Boolean, modifier: Modifier, action: () -> Unit, accent: Boolean = false) {
    Button(
        onClick = action,
        enabled = enabled,
        modifier = modifier.height(58.dp),
        shape = RoundedCornerShape(16.dp),
        colors = ButtonDefaults.buttonColors(
            containerColor = if (accent) Color(0xFF293A63) else Color(0xFF182238),
            contentColor = if (accent) Color(0xFF9BBDFF) else Color.White
        ),
        contentPadding = PaddingValues(0.dp)
    ) {
        Text(label, fontSize = 25.sp, fontWeight = FontWeight.Bold)
    }
}
