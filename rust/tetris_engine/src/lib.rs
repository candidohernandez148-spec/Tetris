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
        let level = level.clamp(1, 10) as u32;
        let handicap = handicap.min(9);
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
        let next_piece = rng.piece();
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
        let id = self.next_piece;
        self.next_piece = self.rng.piece();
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
        600u32.saturating_sub(33u32.saturating_mul(self.level))
    }

    pub fn snapshot(&self) -> Snapshot {
        let mut board = self.board;
        let mut active_cells = [0i32; 8];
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

#[repr(C)]
pub struct Snapshot {
    pub board: [u8; CELLS],
    pub active_cells: [i32; 8],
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
pub extern "C" fn tetris_create(level: u8, handicap: u8, seed: u64) -> *mut Game {
    Box::into_raw(Box::new(Game::new(level, handicap, seed)))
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
}
