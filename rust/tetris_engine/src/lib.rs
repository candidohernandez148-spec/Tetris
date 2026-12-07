//! Motor nativo del Tetris Pascal (referencia de reglas, no traducción literal).
//! Tablero 12x20, siete piezas definidas en EscogeFicha y ABI C para Dart FFI.

use std::ptr;

pub const WIDTH: usize = 12;
pub const HEIGHT: usize = 21;
const CELLS: usize = WIDTH * HEIGHT;

#[derive(Clone, Copy)]
struct Piece {
    id: u8,
    offsets: [(i8, i8); 4],
    max_rotations: u8,
    rotation_step: u8,
    x: i8,
    y: i8,
}

fn definition(id: u8) -> ([(i8, i8); 4], u8) {
    match id {
        1 => ([(0, 0), (0, -1), (0, 1), (1, 1)], 4),
        2 => ([(0, 0), (-1, 0), (1, 0), (0, -1)], 4),
        3 => ([(0, 0), (0, -1), (1, 0), (1, 1)], 2),
        4 => ([(0, 0), (-1, 0), (1, 0), (2, 0)], 2),
        5 => ([(0, 0), (1, 0), (0, -1), (1, -1)], 1),
        6 => ([(0, 0), (0, -1), (0, 1), (-1, 1)], 4),
        _ => ([(0, 0), (-1, 0), (0, -1), (-1, 1)], 2),
    }
}

#[derive(Clone, Copy)]
struct Random(u64);

impl Random {
    fn new(seed: u64) -> Self {
        Self(if seed == 0 { 0x9E37_79B9_7F4A_7C15 } else { seed })
    }

    fn next(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x << 13;
        x ^= x >> 7;
        x ^= x << 17;
        self.0 = x;
        x
    }

    fn piece(&mut self) -> u8 {
        (self.next() % 7 + 1) as u8
    }

    fn spawn_x(&mut self) -> i8 {
        (self.next() % 5 + 2) as i8 // Pascal random(5)+3, convertido a base cero.
    }
}

pub struct Game {
    board: [u8; CELLS],
    current: Piece,
    next_piece: u8,
    preview: [u8; 5],
    held_piece: u8,
    hold_used: bool,
    mode: u8,
    level: u32,
    next_level_line: u32,
    handicap: u8,
    total_lines: u32,
    line_counts: [u32; 4], // simples, dobles, triples, cuatro líneas
    score: u64,
    game_over: bool,
    last_cleared_lines: u8,
    rng: Random,
}

impl Game {
    pub fn new(level: u8, handicap: u8, seed: u64) -> Self {
        Self::new_mode(level, handicap, seed, 0)
    }

    pub fn new_mode(level: u8, handicap: u8, seed: u64, mode: u8) -> Self {
        let level = level.clamp(1, 10) as u32;
        let mode = mode.min(4);
        let handicap = if mode == 3 { handicap.max(4).min(9) } else { handicap.min(9) };
        let mut rng = Random::new(seed);
        let mut board = [0u8; CELLS];

        // El Pascal llena aleatoriamente las filas inferiores; los bordes no son celdas jugables.
        for y in (HEIGHT - handicap as usize)..HEIGHT {
            for x in 0..WIDTH {
                if rng.next() % 10 > 3 {
                    board[y * WIDTH + x] = 8;
                }
            }
        }

        let first = rng.piece();
        let mut preview = [0u8; 5];
        for piece in &mut preview { *piece = rng.piece(); }
        let next_piece = preview[0];
        let (offsets, max_rotations) = definition(first);
        let current = Piece {
            id: first,
            offsets,
            max_rotations,
            rotation_step: 1,
            x: 6, // Pascal CdmX=7, base cero.
            y: 1, // Coordenada Pascal; la fila cero queda oculta para el spawn.
        };

        Self {
            board,
            current,
            next_piece,
            preview,
            held_piece: 0,
            hold_used: false,
            mode,
            level,
            next_level_line: 20,
            handicap,
            total_lines: 0,
            line_counts: [0; 4],
            score: 0,
            game_over: false,
            last_cleared_lines: 0,
            rng,
        }
    }

    fn cells_for(piece: Piece) -> [(i8, i8); 4] {
        piece.offsets.map(|(dx, dy)| (piece.x + dx, piece.y + dy))
    }

    fn can_place(&self, piece: Piece) -> bool {
        Self::cells_for(piece).iter().all(|&(x, y)| {
            x >= 0
                && x < WIDTH as i8
                && y >= 0
                && y < HEIGHT as i8
                && self.board[y as usize * WIDTH + x as usize] == 0
        })
    }

    pub fn move_horizontal(&mut self, direction: i8) -> bool {
        if self.game_over || !(-1..=1).contains(&direction) || direction == 0 {
            return false;
        }
        let mut candidate = self.current;
        candidate.x += direction;
        if self.can_place(candidate) {
            self.current = candidate;
            true
        } else {
            false
        }
    }

    pub fn rotate(&mut self) -> bool {
        if self.game_over || self.current.max_rotations <= 1 {
            return false;
        }

        let mut candidate = self.current;
        if candidate.rotation_step < candidate.max_rotations {
            candidate.offsets = candidate.offsets.map(|(x, y)| (-y, x));
            if self.can_place(candidate) {
                candidate.rotation_step += 1;
                self.current = candidate;
                return true;
            }

            // El original solo prueba un desplazamiento al llegar a los límites laterales.
            let wall_kick = if candidate.x > 10 {
                Some(-1)
            } else if candidate.x < 1 {
                Some(1)
            } else {
                None
            };
            if let Some(kick) = wall_kick {
                let mut kicked = candidate;
                kicked.x += kick;
                if self.can_place(kicked) {
                    kicked.rotation_step += 1;
                    self.current = kicked;
                    return true;
                }
            }
            return false;
        }

        // Al llegar al último estado permitido, el Pascal vuelve a la definición inicial.
        let (base, _) = definition(candidate.id);
        candidate.offsets = base;
        candidate.rotation_step = 1;

        let special_kick = match (candidate.id, candidate.x) {
            (2, 11) => Some(-1),
            (4, 0) => Some(1),
            (4, 11) => Some(-2),
            _ => None,
        };

        if let Some(kick) = special_kick {
            let mut kicked = candidate;
            kicked.x += kick;
            if self.can_place(kicked) {
                self.current = kicked;
                return true;
            }
            return false;
        }
        if self.can_place(candidate) {
            self.current = candidate;
            true
        } else {
            false
        }
    }

    fn take_next_piece(&mut self) -> u8 {
        let id = self.preview[0];
        self.preview.rotate_left(1);
        self.preview[4] = self.rng.piece();
        self.next_piece = self.preview[0];
        id
    }

    pub fn hold(&mut self) -> bool {
        if self.game_over || self.hold_used { return false; }
        let outgoing = self.current.id;
        let incoming = if self.held_piece == 0 { self.take_next_piece() } else { self.held_piece };
        self.held_piece = outgoing;
        let (offsets, max_rotations) = definition(incoming);
        self.current = Piece { id: incoming, offsets, max_rotations, rotation_step: 1, x: 6, y: 1 };
        self.hold_used = true;
        if !self.can_place(self.current) { self.game_over = true; }
        true
    }

    pub fn hard_drop(&mut self) -> bool {
        if self.game_over { return false; }
        let mut dropped = self.current;
        loop { let mut below = dropped; below.y += 1; if !self.can_place(below) { break; } dropped = below; }
        self.current = dropped;
        self.lock_piece();
        true
    }

    pub fn tick(&mut self) -> bool {
        if self.game_over {
            return false;
        }
        self.last_cleared_lines = 0;
        let mut below = self.current;
        below.y += 1;
        if self.can_place(below) {
            self.current = below;
            true
        } else {
            self.lock_piece();
            true
        }
    }

    fn lock_piece(&mut self) {
        for (x, y) in Self::cells_for(self.current) {
            if x >= 0 && x < WIDTH as i8 && y >= 0 && y < HEIGHT as i8 {
                self.board[y as usize * WIDTH + x as usize] = self.current.id;
            }
        }

        self.last_cleared_lines = self.clear_lines();
        self.score += ((self.current.y as u64 + self.level as u64 * 2) / 2) as u64;
        // Pascal comprueba el anclaje: CdmY < 2; se conserva la coordenada Pascal.
        if self.current.y < 2 {
            self.game_over = true;
            return;
        }
        if self.mode == 2 && self.total_lines >= 40 { self.game_over = true; return; }
        self.hold_used = false;
        let id = self.take_next_piece();
        let (offsets, max_rotations) = definition(id);
        self.current = Piece {
            id,
            offsets,
            max_rotations,
            rotation_step: 1,
            x: self.rng.spawn_x(),
            y: 1,
        };
    }

    fn clear_lines(&mut self) -> u8 {
        let mut kept = [[0u8; WIDTH]; HEIGHT];
        let hidden_row: [u8; WIDTH] = self.board[..WIDTH].try_into().expect("hidden row width");
        let mut write_row = HEIGHT;
        let mut cleared = 0u32;

        // El original conserva una fila superior oculta y solo limpia las filas 1..20.
        for y in (1..HEIGHT).rev() {
            let row = &self.board[y * WIDTH..(y + 1) * WIDTH];
            if row.iter().all(|cell| *cell != 0) {
                cleared += 1;
            } else {
                write_row -= 1;
                kept[write_row].copy_from_slice(row);
            }
        }

        if cleared == 0 {
            return 0;
        }

        self.board.fill(0);
        self.board[..WIDTH].copy_from_slice(&hidden_row);
        for y in 1..=cleared as usize {
            self.board[y * WIDTH..(y + 1) * WIDTH].copy_from_slice(&hidden_row);
        }
        for (offset, row) in kept.iter().skip(write_row).enumerate() {
            let dst_y = cleared as usize + 1 + offset;
            if dst_y < HEIGHT {
                self.board[dst_y * WIDTH..(dst_y + 1) * WIDTH].copy_from_slice(row);
            }
        }

        self.total_lines += cleared;
        if (1..=4).contains(&cleared) {
            self.line_counts[(cleared - 1) as usize] += 1;
        }

        if self.total_lines >= self.next_level_line {
            self.score += self.line_counts[0] as u64 * 100
                + self.line_counts[1] as u64 * 225
                + self.line_counts[2] as u64 * 350
                + self.line_counts[3] as u64 * 500;
            self.line_counts = [0; 4];
            self.level += 1;
            self.next_level_line += 20;
        }
        cleared as u8
    }

    pub fn gravity_interval_ms(&self) -> u32 {
        let (base, step) = match self.mode { 1 => (700u32, 30u32), 2 => (620, 32), 3 => (560, 28), 4 => (300, 18), _ => (600, 33) };
        base.saturating_sub(step.saturating_mul(self.level)).max(70)
    }

    pub fn snapshot(&self) -> Snapshot {
        let mut board = self.board;
        let mut active_cells = [0i32; 8];
        let mut ghost = self.current;
        loop { let mut below = ghost; below.y += 1; if !self.can_place(below) { break; } ghost = below; }
        let ghost_cells = Self::cells_for(ghost).iter().flat_map(|(x,y)| [*x as i32,*y as i32]).collect::<Vec<_>>();
        for (i, (x, y)) in Self::cells_for(self.current).iter().enumerate() {
            active_cells[i * 2] = *x as i32;
            active_cells[i * 2 + 1] = *y as i32;
            if *x >= 0 && *x < WIDTH as i8 && *y >= 0 && *y < HEIGHT as i8 {
                board[*y as usize * WIDTH + *x as usize] = self.current.id;
            }
        }

        Snapshot {
            board,
            active_cells,
            ghost_cells: ghost_cells.try_into().unwrap_or([0; 8]),
            preview: self.preview,
            held_piece: self.held_piece,
            hold_used: u8::from(self.hold_used),
            mode: self.mode,
            current_piece: self.current.id,
            next_piece: self.next_piece,
            level: self.level,
            lines: self.total_lines,
            score: self.score,
            game_over: u8::from(self.game_over),
            last_cleared_lines: self.last_cleared_lines,
            gravity_interval_ms: self.gravity_interval_ms(),
        }
    }

    #[cfg(test)]
    fn fill_bottom_row_except(&mut self, holes: &[usize]) {
        let y = HEIGHT - 1;
        for x in 0..WIDTH {
            self.board[y * WIDTH + x] = if holes.contains(&x) { 0 } else { 8 };
        }
    }

    #[cfg(test)]
    fn fill_bottom_rows(&mut self, count: usize) {
        for y in (HEIGHT - count)..HEIGHT {
            for x in 0..WIDTH {
                self.board[y * WIDTH + x] = 8;
            }
        }
    }
}

const SAVE_MAGIC: &[u8; 4] = b"TTRS";

fn encode_game(game: &Game) -> Vec<u8> {
    let mut out = Vec::with_capacity(320);
    out.extend_from_slice(SAVE_MAGIC);
    out.extend_from_slice(&game.board);
    out.push(game.current.id);
    for (x, y) in game.current.offsets {
        out.push(x as u8);
        out.push(y as u8);
    }
    out.push(game.current.max_rotations);
    out.push(game.current.rotation_step);
    out.push(game.current.x as u8);
    out.push(game.current.y as u8);
    out.push(game.next_piece);
    out.extend_from_slice(&game.level.to_le_bytes());
    out.extend_from_slice(&game.next_level_line.to_le_bytes());
    out.push(game.handicap);
    out.extend_from_slice(&game.total_lines.to_le_bytes());
    for value in game.line_counts {
        out.extend_from_slice(&value.to_le_bytes());
    }
    out.extend_from_slice(&game.score.to_le_bytes());
    out.push(u8::from(game.game_over));
    out.push(game.last_cleared_lines);
    out.extend_from_slice(&game.rng.0.to_le_bytes());
    out.extend_from_slice(&game.preview);
    out.push(game.held_piece);
    out.push(u8::from(game.hold_used));
    out.push(game.mode);
    out
}

fn decode_game(data: &[u8]) -> Option<Game> {
    if data.len() < 317 || &data[..4] != SAVE_MAGIC {
        return None;
    }
    let mut i = 4usize;
    let mut board = [0u8; CELLS];
    board.copy_from_slice(&data[i..i + CELLS]);
    i += CELLS;
    let id = data[i]; i += 1;
    let mut offsets = [(0i8, 0i8); 4];
    for pair in &mut offsets {
        pair.0 = data[i] as i8; pair.1 = data[i + 1] as i8; i += 2;
    }
    let max_rotations = data[i]; i += 1;
    let rotation_step = data[i]; i += 1;
    let x = data[i] as i8; i += 1;
    let y = data[i] as i8; i += 1;
    let next_piece = data[i]; i += 1;
    let level = u32::from_le_bytes(data[i..i + 4].try_into().ok()?); i += 4;
    let next_level_line = u32::from_le_bytes(data[i..i + 4].try_into().ok()?); i += 4;
    let handicap = data[i]; i += 1;
    let total_lines = u32::from_le_bytes(data[i..i + 4].try_into().ok()?); i += 4;
    let mut line_counts = [0u32; 4];
    for value in &mut line_counts {
        *value = u32::from_le_bytes(data[i..i + 4].try_into().ok()?); i += 4;
    }
    let score = u64::from_le_bytes(data[i..i + 8].try_into().ok()?); i += 8;
    let game_over = data[i] != 0; i += 1;
    let last_cleared_lines = data[i]; i += 1;
    let rng = Random(u64::from_le_bytes(data[i..i + 8].try_into().ok()?)); i += 8;
    let (preview, held_piece, hold_used, mode) = if data.len() >= i + 8 {
        let mut queue = [0u8; 5]; queue.copy_from_slice(&data[i..i + 5]);
        (queue, data[i + 5], data[i + 6] != 0, data[i + 7].min(4))
    } else { ([next_piece, 1, 2, 3, 4], 0, false, 0) };
    if !(1..=7).contains(&id) || !(1..=7).contains(&next_piece) || preview.iter().any(|p| !(1..=7).contains(p)) || held_piece > 7 || max_rotations == 0 {
        return None;
    }
    Some(Game {
        board,
        current: Piece { id, offsets, max_rotations, rotation_step, x, y },
        next_piece, preview, held_piece, hold_used, mode, level, next_level_line, handicap, total_lines, line_counts,
        score, game_over, last_cleared_lines, rng,
    })
}

#[no_mangle]
pub unsafe extern "C" fn tetris_save(game: *const Game, output: *mut u8, capacity: usize) -> usize {
    let Some(game) = game.as_ref() else { return 0; };
    if output.is_null() { return 0; }
    let bytes = encode_game(game);
    if capacity < bytes.len() { return bytes.len(); }
    ptr::copy_nonoverlapping(bytes.as_ptr(), output, bytes.len());
    bytes.len()
}

#[no_mangle]
pub unsafe extern "C" fn tetris_restore(input: *const u8, length: usize) -> *mut Game {
    if input.is_null() || length < 317 { return ptr::null_mut(); }
    let data = std::slice::from_raw_parts(input, length);
    decode_game(data).map_or(ptr::null_mut(), |game| Box::into_raw(Box::new(game)))
}

#[repr(C)]
pub struct Snapshot {
    pub board: [u8; CELLS],
    pub active_cells: [i32; 8],
    pub ghost_cells: [i32; 8],
    pub preview: [u8; 5],
    pub held_piece: u8,
    pub hold_used: u8,
    pub mode: u8,
    pub current_piece: u8,
    pub next_piece: u8,
    pub level: u32,
    pub lines: u32,
    pub score: u64,
    pub game_over: u8,
    pub last_cleared_lines: u8,
    pub gravity_interval_ms: u32,
}

#[no_mangle]
pub extern "C" fn tetris_create(level: u8, handicap: u8, seed: u64, mode: u8) -> *mut Game {
    Box::into_raw(Box::new(Game::new_mode(level, handicap, seed, mode)))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_destroy(game: *mut Game) {
    if !game.is_null() {
        drop(Box::from_raw(game));
    }
}

#[no_mangle]
pub unsafe extern "C" fn tetris_move(game: *mut Game, direction: i8) -> u8 {
    game.as_mut().map_or(0, |g| u8::from(g.move_horizontal(direction)))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_rotate(game: *mut Game) -> u8 {
    game.as_mut().map_or(0, |g| u8::from(g.rotate()))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_hold(game: *mut Game) -> u8 {
    game.as_mut().map_or(0, |g| u8::from(g.hold()))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_hard_drop(game: *mut Game) -> u8 {
    game.as_mut().map_or(0, |g| u8::from(g.hard_drop()))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_tick(game: *mut Game) -> u8 {
    game.as_mut().map_or(0, |g| u8::from(g.tick()))
}

#[no_mangle]
pub unsafe extern "C" fn tetris_snapshot(game: *const Game, out: *mut Snapshot) -> u8 {
    match (game.as_ref(), out.as_mut()) {
        (Some(g), Some(snapshot)) => {
            ptr::write(snapshot, g.snapshot());
            1
        }
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn all_seven_source_piece_definitions_have_four_cells() {
        for id in 1..=7 {
            let (cells, rotations) = definition(id);
            assert_eq!(cells.len(), 4);
            assert!((1..=4).contains(&rotations));
        }
    }

    #[test]
    fn selected_level_and_gravity_match_source_formula() {
        let game = Game::new(1, 0, 7);
        assert_eq!(game.level, 1);
        assert_eq!(game.gravity_interval_ms(), 567);
        let fast = Game::new(10, 0, 7);
        assert_eq!(fast.gravity_interval_ms(), 270);
    }

    #[test]
    fn handicap_is_clamped_to_nine_rows() {
        let no_handicap = Game::new(1, 0, 7);
        let full_handicap = Game::new(1, 255, 7);
        assert_eq!(no_handicap.handicap, 0);
        assert_eq!(full_handicap.handicap, 9);
    }

    #[test]
    fn horizontal_movement_cannot_leave_the_board() {
        let mut game = Game::new(1, 0, 12);
        for _ in 0..30 {
            game.move_horizontal(-1);
        }
        for (x, _) in Game::cells_for(game.current) {
            assert!(x >= 0 && x < WIDTH as i8);
        }
    }

    #[test]
    fn completed_rows_are_removed_and_counted() {
        let mut game = Game::new(1, 0, 9);
        game.fill_bottom_row_except(&[]);
        game.clear_lines();
        assert_eq!(game.total_lines, 1);
        assert!(game.board[(HEIGHT - 1) * WIDTH..].iter().all(|cell| *cell == 0));
    }

    #[test]
    fn four_line_score_is_awarded_at_level_transition() {
        let mut game = Game::new(1, 0, 9);
        game.total_lines = 16;
        game.next_level_line = 20;
        game.fill_bottom_rows(4);
        game.clear_lines();
        assert_eq!(game.level, 2);
        assert_eq!(game.score, 500);
        assert_eq!(game.total_lines, 20);
    }

    #[test]
    fn hold_can_be_used_once_per_piece_and_resets_after_lock() {
        let mut game = Game::new_mode(1, 0, 123, 0);
        let original = game.current.id;
        assert!(game.hold());
        assert_eq!(game.held_piece, original);
        assert!(game.hold_used);
        assert!(!game.hold());
        while { let mut below = game.current; below.y += 1; game.can_place(below) } {
            game.current.y += 1;
        }
        game.lock_piece();
        assert!(!game.hold_used);
        assert!(game.hold());
    }

    #[test]
    fn snapshot_contains_a_valid_ghost_and_five_preview_pieces() {
        let game = Game::new_mode(1, 0, 456, 0);
        let snapshot = game.snapshot();
        assert_eq!(snapshot.preview.len(), 5);
        assert!(snapshot.preview.iter().all(|piece| (1..=7).contains(piece)));
        for i in 0..4 {
            assert!(snapshot.ghost_cells[i * 2 + 1] >= snapshot.active_cells[i * 2 + 1]);
        }
    }

    #[test]
    fn game_modes_apply_distinct_gravity_and_survival_handicap() {
        let marathon = Game::new_mode(1, 0, 7, 0);
        let classic = Game::new_mode(1, 0, 7, 1);
        let turbo = Game::new_mode(1, 0, 7, 4);
        let survival = Game::new_mode(1, 0, 7, 3);
        assert!(classic.gravity_interval_ms() > marathon.gravity_interval_ms());
        assert!(turbo.gravity_interval_ms() < marathon.gravity_interval_ms());
        assert_eq!(survival.handicap, 4);
    }

    #[test]
    fn race_mode_finishes_after_forty_lines() {
        let mut game = Game::new_mode(1, 0, 9, 2);
        game.total_lines = 39;
        game.fill_bottom_row_except(&[]);
        game.clear_lines();
        game.lock_piece();
        assert!(game.game_over);
    }

    #[test]
    fn saved_game_round_trip_preserves_board_piece_score_and_rng() {
        let mut game = Game::new(3, 2, 12345);
        game.move_horizontal(-1);
        game.rotate();
        for _ in 0..8 {
            game.tick();
        }
        game.score = 987;
        let restored = decode_game(&encode_game(&game)).expect("valid save should restore");
        let original = game.snapshot();
        let recovered = restored.snapshot();
        assert_eq!(recovered.board, original.board);
        assert_eq!(recovered.active_cells, original.active_cells);
        assert_eq!(recovered.current_piece, original.current_piece);
        assert_eq!(recovered.next_piece, original.next_piece);
        assert_eq!(recovered.level, original.level);
        assert_eq!(recovered.lines, original.lines);
        assert_eq!(recovered.score, original.score);
        assert_eq!(recovered.game_over, original.game_over);
        assert_eq!(restored.rng.0, game.rng.0);
    }
}
