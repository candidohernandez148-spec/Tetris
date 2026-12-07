package com.candidohernandez.tetris

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import android.content.Context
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

private enum class GameMode(val title: String, val subtitle: String) {
    MARATHON("Maratón", "Llega a 150 líneas"),
    SPRINT("Sprint 40", "Completa 40 líneas"),
    ULTRA("Ultra", "Consigue puntos en 2 minutos"),
    CLASSIC("Clásico", "Reglas retro"),
    SURVIVAL("Supervivencia", "Resiste la basura ascendente"),
    ZEN("Zen", "Juega sin presión"),
    TURBO("Turbo", "Velocidad extrema")
}

private data class Piece(val type: Int, val rotation: Int = 0, val x: Int = 3, val y: Int = 0) {
    fun cells(): List<Pair<Int, Int>> {
        var matrix = shapes[type].map { row -> row.map { it == '1' } }
        repeat(rotation.mod(4)) {
            val h = matrix.size
            val w = matrix.first().size
            matrix = List(w) { r -> List(h) { c -> matrix[h - 1 - c][r] } }
        }
        return buildList {
            matrix.forEachIndexed { row, line ->
                line.forEachIndexed { col, filled -> if (filled) add(x + col to y + row) }
            }
        }
    }
}

private data class GameState(
    val board: List<List<Int>> = List(ROWS) { List(COLS) { -1 } },
    val active: Piece = Piece(0),
    val queue: List<Int> = listOf(1, 2, 3, 4, 5, 6, 0, 1, 2),
    val hold: Int? = null,
    val holdUsed: Boolean = false,
    val score: Int = 0,
    val lines: Int = 0,
    val level: Int = 1,
    val combo: Int = -1,
    val bestCombo: Int = 0,
    val backToBack: Boolean = false,
    val playing: Boolean = false,
    val over: Boolean = false,
    val mode: GameMode = GameMode.MARATHON,
    val seconds: Int = 0,
    val timeLeft: Int = 120,
    val lastRotate: Boolean = false,
    val pieces: Int = 0,
    val tSpins: Int = 0
)

private fun bag(): List<Int> = (0..6).shuffled()
private fun refill(queue: List<Int>): List<Int> {
    var result = queue
    while (result.size < 8) result = result + bag()
    return result
}
private fun valid(board: List<List<Int>>, piece: Piece): Boolean =
    piece.cells().all { (x, y) -> x in 0 until COLS && y < ROWS && (y < 0 || board[y][x] == -1) }

private fun freshGame(mode: GameMode, startLevel: Int = 1): GameState {
    val q = refill(bag())
    val initial = GameState(active = Piece(q.first()), queue = q.drop(1), mode = mode,
        level = if (mode == GameMode.CLASSIC) startLevel.coerceIn(1, 20) else startLevel.coerceIn(1, 15),
        playing = true)
    return initial
}

private fun spawn(state: GameState): GameState {
    val q = refill(state.queue)
    val piece = Piece(q.first())
    val next = state.copy(active = piece, queue = q.drop(1), holdUsed = false, lastRotate = false)
    return if (valid(next.board, piece)) next else next.copy(playing = false, over = true)
}

private fun ghostY(state: GameState): Int {
    var y = state.active.y
    while (valid(state.board, state.active.copy(y = y + 1))) y++
    return y
}

private fun isTSpin(state: GameState): Boolean {
    if (!state.lastRotate || state.active.type != 5) return false
    val px = state.active.x + 1
    val py = state.active.y + 1
    val corners = listOf(px - 1 to py - 1, px + 1 to py - 1, px - 1 to py + 1, px + 1 to py + 1)
    return corners.count { (x, y) -> x !in 0 until COLS || y !in 0 until ROWS || state.board[y][x] >= 0 } >= 3
}

private fun lock(state: GameState): GameState {
    val spin = isTSpin(state)
    if (state.active.cells().any { (_, y) -> y < 0 }) return state.copy(playing = false, over = true)
    val mutable = state.board.map { it.toMutableList() }
    state.active.cells().forEach { (x, y) -> if (y in 0 until ROWS && x in 0 until COLS) mutable[y][x] = state.active.type }
    val remaining = mutable.filter { row -> row.any { it == -1 } }
    val cleared = ROWS - remaining.size
    val board = List(cleared) { MutableList(COLS) { -1 } } + remaining
    val points = when {
        spin && cleared == 3 -> 1600
        spin && cleared == 2 -> 1200
        spin && cleared == 1 -> 800
        spin -> 400
        cleared == 1 -> 100
        cleared == 2 -> 300
        cleared == 3 -> 500
        cleared == 4 -> 800
        else -> 0
    }
    val difficult = cleared == 4 || (spin && cleared > 0)
    val b2bBonus = if (difficult && state.backToBack) points / 2 else 0
    val combo = if (cleared > 0) state.combo + 1 else -1
    val comboBonus = if (cleared > 0 && combo > 0) combo * 50 else 0
    val newLines = state.lines + cleared
    val newLevel = if (state.mode == GameMode.CLASSIC) (state.level + newLines / 10 - state.lines / 10).coerceAtMost(20) else (newLines / 10 + 1).coerceAtMost(20)
    val scored = state.score + (points + b2bBonus + comboBonus) * state.level
    val updated = state.copy(
        board = board, score = scored, lines = newLines, level = newLevel,
        combo = combo, bestCombo = maxOf(state.bestCombo, combo), backToBack = if (difficult) true else if (cleared > 0) false else state.backToBack,
        pieces = state.pieces + 1, tSpins = state.tSpins + if (spin) 1 else 0
    )
    val goalReached = (state.mode == GameMode.SPRINT && newLines >= 40) || (state.mode == GameMode.MARATHON && newLines >= 150)
    return if (goalReached) updated.copy(playing = false, over = true) else spawn(updated)
}

private fun tick(state: GameState): GameState {
    if (!state.playing || state.over) return state
    val down = state.active.copy(y = state.active.y + 1)
    return if (valid(state.board, down)) state.copy(active = down, lastRotate = false) else lock(state)
}
private fun move(state: GameState, dx: Int, dy: Int): GameState {
    if (!state.playing || state.over) return state
    val moved = state.active.copy(x = state.active.x + dx, y = state.active.y + dy)
    if (valid(state.board, moved)) return state.copy(active = moved, score = state.score + if (dy > 0) 1 else 0, lastRotate = false)
    return if (dy > 0) lock(state) else state
}
private fun rotate(state: GameState, direction: Int): GameState {
    if (!state.playing || state.over) return state
    val rotated = state.active.copy(rotation = (state.active.rotation + direction + 4).mod(4))
    for (kick in listOf(0, -1, 1, -2, 2)) {
        val shifted = rotated.copy(x = rotated.x + kick)
        if (valid(state.board, shifted)) return state.copy(active = shifted, lastRotate = true)
    }
    return state
}
private fun hardDrop(state: GameState): GameState {
    if (!state.playing || state.over) return state
    val y = ghostY(state)
    return lock(state.copy(active = state.active.copy(y = y), score = state.score + (y - state.active.y) * 2, lastRotate = state.lastRotate))
}
private fun holdPiece(state: GameState, enabled: Boolean): GameState {
    if (!enabled || !state.playing || state.over || state.holdUsed) return state
    val current = state.active.type
    return if (state.hold == null) {
        val q = refill(state.queue)
        val next = state.copy(hold = current, active = Piece(q.first()), queue = q.drop(1), holdUsed = true, lastRotate = false)
        if (valid(next.board, next.active)) next else next.copy(playing = false, over = true)
    } else {
        val next = state.copy(hold = current, active = Piece(state.hold), holdUsed = true, lastRotate = false)
        if (valid(next.board, next.active)) next else next.copy(playing = false, over = true)
    }
}
private fun secondTick(state: GameState): GameState {
    if (!state.playing || state.over) return state
    val nextSeconds = state.seconds + 1
    if (state.mode == GameMode.ULTRA && state.timeLeft <= 1) return state.copy(seconds = nextSeconds, timeLeft = 0, playing = false, over = true)
    var next = state.copy(seconds = nextSeconds, timeLeft = if (state.mode == GameMode.ULTRA) state.timeLeft - 1 else state.timeLeft)
    if (state.mode == GameMode.SURVIVAL && nextSeconds % 20 == 0) {
        if (next.board.first().any { it >= 0 }) return next.copy(playing = false, over = true)
        val hole = Random.nextInt(COLS)
        val garbage = List(COLS) { x -> if (x == hole) -1 else 7 }
        next = next.copy(board = next.board.drop(1) + listOf(garbage), active = next.active.copy(y = next.active.y - 1))
        if (!valid(next.board, next.active)) next = next.copy(playing = false, over = true)
    }
    return next
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = android.graphics.Color.rgb(8, 12, 23)
        window.navigationBarColor = android.graphics.Color.rgb(8, 12, 23)
        setContent { TetrisApp() }
    }
}

@Composable
private fun TetrisApp() {
    val context = androidx.compose.ui.platform.LocalContext.current
    val prefs = remember { context.getSharedPreferences("tetris_scores", Context.MODE_PRIVATE) }
    var mode by remember { mutableStateOf(GameMode.MARATHON) }
    var game by remember { mutableStateOf(freshGame(mode)) }
    var settingsOpen by remember { mutableStateOf(false) }
    var ghostEnabled by remember { mutableStateOf(prefs.getBoolean("ghost", true)) }
    var holdEnabled by remember { mutableStateOf(prefs.getBoolean("hold", true)) }
    var showNext by remember { mutableIntStateOf(prefs.getInt("next_count", 3).coerceIn(1, 5)) }
    var startLevel by remember { mutableIntStateOf(1) }
    var paused by remember { mutableStateOf(false) }
    val bestKey = "best_${mode.name.lowercase()}"
    var best by remember(mode) { mutableIntStateOf(prefs.getInt(bestKey, 0)) }

    LaunchedEffect(game.score, mode) {
        if (game.score > best) {
            best = game.score
            prefs.edit().putInt(bestKey, game.score).apply()
        }
    }
    LaunchedEffect(game.playing, game.level, game.mode, paused) {
        while (game.playing && !game.over && !paused) {
            val base = when (game.mode) {
                GameMode.TURBO -> 75L
                GameMode.CLASSIC -> (850L - (game.level - 1) * 38L).coerceAtLeast(90L)
                GameMode.ZEN -> 850L
                else -> (780L - (game.level - 1) * 55L).coerceAtLeast(75L)
            }
            delay(base)
            game = tick(game)
        }
    }
    LaunchedEffect(game.playing, game.over, paused) {
        while (game.playing && !game.over && !paused) {
            delay(1000)
            game = secondTick(game)
        }
    }

    MaterialTheme(colorScheme = darkColorScheme(primary = Color(0xFF64E5E9), secondary = Color(0xFF9C8BFF), background = Color(0xFF080C17), surface = Color(0xFF151D30))) {
        Column(
            Modifier.fillMaxSize().background(Color(0xFF080C17)).padding(horizontal = 14.dp, vertical = 8.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("TETRIS", color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.Black, letterSpacing = 3.sp)
                    Text("EDICIÓN MÓVIL", color = Color(0xFF8492AD), fontSize = 9.sp, letterSpacing = 2.sp)
                }
                IconTextButton("⚙", "Ajustes") { settingsOpen = true }
                Spacer(Modifier.width(6.dp))
                IconTextButton(if (paused) "▶" else "Ⅱ", if (paused) "Seguir" else "Pausa") {
                    if (game.playing) paused = !paused
                }
            }
            Spacer(Modifier.height(10.dp))
            Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                GameMode.values().forEach { item ->
                    FilterChip(selected = mode == item, onClick = {
                        mode = item
                        paused = false
                        game = freshGame(item, startLevel)
                    }, label = { Text(item.title, fontSize = 11.sp) })
                }
            }
            Spacer(Modifier.height(8.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                StatCard("PUNTOS", game.score.toString(), Modifier.weight(1f))
                StatCard("LÍNEAS", game.lines.toString(), Modifier.weight(1f))
                StatCard("NIVEL", game.level.toString(), Modifier.weight(1f))
                StatCard(if (mode == GameMode.ULTRA) "TIEMPO" else "RÉCORD", if (mode == GameMode.ULTRA) "${game.timeLeft}s" else best.toString(), Modifier.weight(1f))
            }
            Spacer(Modifier.height(8.dp))
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                PreviewCard("RETENER", Modifier.weight(0.9f), game.hold, enabled = holdEnabled && mode != GameMode.CLASSIC)
                Box(Modifier.weight(2.8f).fillMaxHeight(0.0f).height(1.dp))
                PreviewQueue(game.queue.take(showNext), Modifier.weight(1.1f))
            }
            Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                BoardView(game, ghostEnabled, Modifier.fillMaxHeight().fillMaxWidth())
                if (!game.playing || game.over || paused) {
                    Surface(color = Color(0xEE111A2B), shape = RoundedCornerShape(20.dp), modifier = Modifier.padding(20.dp)) {
                        Column(Modifier.padding(20.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                            Text(when {
                                paused -> "PAUSADO"
                                game.over && mode == GameMode.SPRINT && game.lines >= 40 -> "¡40 LÍNEAS!"
                                game.over && mode == GameMode.MARATHON && game.lines >= 150 -> "¡MARATÓN COMPLETADO!"
                                game.over && mode == GameMode.ULTRA -> "TIEMPO TERMINADO"
                                game.over -> "FIN DE PARTIDA"
                                else -> "LISTO PARA JUGAR"
                            }, color = Color.White, fontWeight = FontWeight.Black, fontSize = 19.sp, textAlign = TextAlign.Center)
                            Spacer(Modifier.height(7.dp))
                            Text("${game.score} puntos  ·  ${game.lines} líneas", color = Color(0xFFADB9D0), fontSize = 12.sp)
                            if (game.combo > 1) Text("Mejor combo: ${game.bestCombo}", color = Color(0xFF64E5E9), fontSize = 12.sp)
                            Spacer(Modifier.height(12.dp))
                            Button(onClick = {
                                if (paused && !game.over) paused = false
                                else { game = freshGame(mode, startLevel); paused = false }
                            }) { Text(if (paused) "CONTINUAR" else if (game.over) "JUGAR OTRA VEZ" else "EMPEZAR") }
                        }
                    }
                }
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("${mode.title.uppercase()} · ${mode.subtitle}", color = Color(0xFF8D9AB3), fontSize = 9.sp, letterSpacing = 0.7.sp)
                Text("COMBO ${game.combo.coerceAtLeast(0)}   T-SPIN ${game.tSpins}", color = Color(0xFF64DCE3), fontSize = 9.sp, fontWeight = FontWeight.Bold)
            }
            Spacer(Modifier.height(7.dp))
            ControlPanel(
                enabled = game.playing && !paused,
                onLeft = { game = move(game, -1, 0) },
                onRight = { game = move(game, 1, 0) },
                onDown = { game = move(game, 0, 1) },
                onRotate = { game = rotate(game, 1) },
                onRotateBack = { game = rotate(game, -1) },
                onDrop = { game = hardDrop(game) },
                onHold = { game = holdPiece(game, holdEnabled) },
                holdEnabled = holdEnabled
            )
            Spacer(Modifier.height(4.dp))
        }
    }

    if (settingsOpen) {
        AlertDialog(
            onDismissRequest = { settingsOpen = false },
            title = { Text("Ajustes de juego") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    SettingSwitch("Pieza fantasma", ghostEnabled) {
                        ghostEnabled = it; prefs.edit().putBoolean("ghost", it).apply()
                    }
                    SettingSwitch("Retener pieza", holdEnabled) {
                        holdEnabled = it; prefs.edit().putBoolean("hold", it).apply()
                    }
                    Text("Piezas siguientes: $showNext", color = MaterialTheme.colorScheme.onSurface)
                    Slider(value = showNext.toFloat(), onValueChange = {
                        showNext = it.toInt().coerceIn(1, 5)
                        prefs.edit().putInt("next_count", showNext).apply()
                    }, valueRange = 1f..5f, steps = 3)
                    Text("Nivel inicial: $startLevel", color = MaterialTheme.colorScheme.onSurface)
                    Slider(value = startLevel.toFloat(), onValueChange = { startLevel = it.toInt().coerceIn(1, 10) }, valueRange = 1f..10f, steps = 8)
                }
            },
            confirmButton = { TextButton(onClick = { settingsOpen = false }) { Text("LISTO") } },
            dismissButton = { TextButton(onClick = { game = freshGame(mode, startLevel); paused = false; settingsOpen = false }) { Text("REINICIAR") } }
        )
    }
}

@Composable
private fun SettingSwitch(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, modifier = Modifier.weight(1f), color = MaterialTheme.colorScheme.onSurface, fontSize = 13.sp)
        Switch(checked = checked, onCheckedChange = onChange)
    }
}
@Composable
private fun IconTextButton(symbol: String, label: String, onClick: () -> Unit) {
    Surface(color = Color(0xFF172238), shape = RoundedCornerShape(12.dp), modifier = Modifier.clickable(onClick = onClick)) {
        Column(Modifier.padding(horizontal = 11.dp, vertical = 5.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(symbol, color = Color(0xFFB7C6E2), fontSize = 18.sp, fontWeight = FontWeight.Bold)
            Text(label, color = Color(0xFF9BA9C2), fontSize = 8.sp)
        }
    }
}
@Composable
private fun StatCard(label: String, value: String, modifier: Modifier = Modifier) {
    Surface(modifier, color = Color(0xFF151D30), shape = RoundedCornerShape(12.dp)) {
        Column(Modifier.padding(horizontal = 8.dp, vertical = 7.dp)) {
            Text(label, color = Color(0xFF8492AA), fontSize = 8.sp, letterSpacing = 0.8.sp, fontWeight = FontWeight.Bold)
            Text(value, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1)
        }
    }
}
@Composable
private fun PreviewCard(title: String, modifier: Modifier, type: Int?, enabled: Boolean) {
    Surface(modifier.height(66.dp), color = Color(0xFF121A2B), shape = RoundedCornerShape(12.dp)) {
        Column(Modifier.padding(5.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(title, color = Color(0xFF8997B0), fontSize = 8.sp, fontWeight = FontWeight.Bold)
            if (enabled && type != null) MiniPiece(type, Modifier.fillMaxWidth().weight(1f)) else Text("—", color = Color(0xFF65728A), modifier = Modifier.weight(1f))
        }
    }
}
@Composable
private fun PreviewQueue(types: List<Int>, modifier: Modifier) {
    Surface(modifier.height(66.dp), color = Color(0xFF121A2B), shape = RoundedCornerShape(12.dp)) {
        Column(Modifier.padding(5.dp)) {
            Text("SIGUIENTES", color = Color(0xFF8997B0), fontSize = 8.sp, fontWeight = FontWeight.Bold)
            Row(Modifier.fillMaxWidth().weight(1f), horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically) {
                types.forEach { MiniPiece(it, Modifier.weight(1f).fillMaxHeight()) }
            }
        }
    }
}
@Composable
private fun MiniPiece(type: Int, modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val matrix = shapes[type]
        val cell = minOf(size.width / 5f, size.height / 3.2f)
        val left = (size.width - matrix.first().length * cell) / 2f
        val top = (size.height - matrix.size * cell) / 2f
        matrix.forEachIndexed { y, row -> row.forEachIndexed { x, c ->
            if (c == '1') drawRoundRect(palette[type], Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), CornerRadius(3f))
        } }
    }
}
@Composable
private fun BoardView(game: GameState, ghostEnabled: Boolean, modifier: Modifier = Modifier) {
    Canvas(modifier) {
        val cell = minOf(size.width / COLS, size.height / ROWS)
        val left = (size.width - cell * COLS) / 2f
        val top = (size.height - cell * ROWS) / 2f
        drawRoundRect(Color(0xFF111A2B), Offset(left - 3f, top - 3f), Size(cell * COLS + 6f, cell * ROWS + 6f), CornerRadius(10f))
        for (y in 0 until ROWS) for (x in 0 until COLS) {
            val value = game.board[y][x]
            val color = when (value) { 7 -> Color(0xFF7C8496); in 0..6 -> palette[value]; else -> Color(0xFF1A263B) }
            drawRoundRect(color, Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), CornerRadius(cell * 0.13f))
            if (value >= 0) drawRoundRect(Color.White.copy(alpha = 0.16f), Offset(left + x * cell + 2f, top + y * cell + 2f), Size(cell - 4f, cell * 0.18f), CornerRadius(cell * 0.1f))
        }
        if (ghostEnabled && game.playing) {
            val gy = ghostY(game)
            game.active.cells().forEach { (x, y) ->
                val ghostCellY = gy + (y - game.active.y)
                if (x in 0 until COLS && ghostCellY in 0 until ROWS) {
                    drawRoundRect(palette[game.active.type].copy(alpha = 0.18f), Offset(left + x * cell + 1f, top + ghostCellY * cell + 1f), Size(cell - 2f, cell - 2f), CornerRadius(cell * 0.13f))
                    drawRoundRect(palette[game.active.type].copy(alpha = 0.7f), Offset(left + x * cell + 1f, top + ghostCellY * cell + 1f), Size(cell - 2f, cell - 2f), CornerRadius(cell * 0.13f), style = androidx.compose.ui.graphics.drawscope.Stroke(width = 1.2f))
                }
            }
        }
        game.active.cells().forEach { (x, y) ->
            if (x in 0 until COLS && y in 0 until ROWS) {
                val color = palette[game.active.type]
                drawRoundRect(color, Offset(left + x * cell + 1f, top + y * cell + 1f), Size(cell - 2f, cell - 2f), CornerRadius(cell * 0.13f))
                drawRoundRect(Color.White.copy(alpha = 0.2f), Offset(left + x * cell + 2f, top + y * cell + 2f), Size(cell - 4f, cell * 0.18f), CornerRadius(cell * 0.1f))
            }
        }
    }
}
@Composable
private fun ControlPanel(
    enabled: Boolean, onLeft: () -> Unit, onRight: () -> Unit, onDown: () -> Unit,
    onRotate: () -> Unit, onRotateBack: () -> Unit, onDrop: () -> Unit, onHold: () -> Unit, holdEnabled: Boolean
) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            GameButton("HOLD", enabled && holdEnabled, Modifier.weight(1f), onHold, small = true)
            GameButton("↶", enabled, Modifier.weight(1f), onRotateBack)
            GameButton("↻", enabled, Modifier.weight(1f), onRotate, accent = true)
            GameButton("CAÍDA", enabled, Modifier.weight(1.25f), onDrop, accent = true, small = true)
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            GameButton("←", enabled, Modifier.weight(1f), onLeft)
            GameButton("↓", enabled, Modifier.weight(1f), onDown)
            GameButton("→", enabled, Modifier.weight(1f), onRight)
        }
    }
}
@Composable
private fun GameButton(label: String, enabled: Boolean, modifier: Modifier, action: () -> Unit, accent: Boolean = false, small: Boolean = false) {
    Button(
        onClick = action, enabled = enabled, modifier = modifier.height(if (small) 40.dp else 48.dp),
        shape = RoundedCornerShape(12.dp),
        colors = ButtonDefaults.buttonColors(containerColor = if (accent) Color(0xFF293C64) else Color(0xFF18243A), contentColor = if (accent) Color(0xFF9FC7FF) else Color.White),
        contentPadding = PaddingValues(0.dp)
    ) { Text(label, fontSize = if (small) 12.sp else 22.sp, fontWeight = FontWeight.Bold) }
}
