module vtui

import term.ui as tui

// Cell adalah satu sel layar: rune yang digambar beserta warnanya.
pub struct Cell {
pub mut:
	ch   rune      = ` `
	fg   tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg   tui.Color
	bold bool
}

// blank_cell mengembalikan sel kosong default (spasi, fg putih, bg hitam).
pub fn blank_cell() Cell {
	return Cell{}
}

// CellBuffer adalah buffer sel ukuran tetap (baris-major) untuk satu frame.
pub struct CellBuffer {
pub mut:
	width  int
	height int
	cells  []Cell
}

// new_cell_buffer membuat buffer width×height berisi blank_cell.
// Dimensi negatif dianggap 0.
pub fn new_cell_buffer(width int, height int) CellBuffer {
	w := if width < 0 { 0 } else { width }
	h := if height < 0 { 0 } else { height }
	mut b := CellBuffer{
		width:  w
		height: h
	}
	for _ in 0 .. w * h {
		b.cells << blank_cell()
	}
	return b
}

fn (b &CellBuffer) in_bounds(x int, y int) bool {
	return x >= 0 && x < b.width && y >= 0 && y < b.height
}

// get_cell mengembalikan sel di (x, y); di luar batas mengembalikan blank_cell.
pub fn (b &CellBuffer) get_cell(x int, y int) Cell {
	if !b.in_bounds(x, y) {
		return blank_cell()
	}
	return b.cells[y * b.width + x]
}

// set_cell menulis sel di (x, y); di luar batas adalah no-op (clip).
pub fn (mut b CellBuffer) set_cell(x int, y int, cell Cell) {
	if b.in_bounds(x, y) {
		b.cells[y * b.width + x] = cell
	}
}

// set_text menulis string mulai (x, y) dengan fg/bg seragam; ter-clip di tepi kanan/bawah.
pub fn (mut b CellBuffer) set_text(x int, y int, text string, fg tui.Color, bg tui.Color) {
	for i, ch in text.runes() {
		b.set_cell(x + i, y, Cell{
			ch: ch
			fg: fg
			bg: bg
		})
	}
}

// fill_rect mengisi persegi (x, y, w, h) dengan cell; ter-clip di batas buffer.
pub fn (mut b CellBuffer) fill_rect(x int, y int, w int, h int, cell Cell) {
	for yy in y .. y + h {
		for xx in x .. x + w {
			b.set_cell(xx, yy, cell)
		}
	}
}

// clear mengisi seluruh buffer dengan cell.
pub fn (mut b CellBuffer) clear(cell Cell) {
	for i in 0 .. b.cells.len {
		b.cells[i] = cell
	}
}

// clone mengembalikan salinan buffer (slice sel ikut disalin).
pub fn (b &CellBuffer) clone() CellBuffer {
	return CellBuffer{
		width:  b.width
		height: b.height
		cells:  b.cells.clone()
	}
}

// Change adalah satu sel yang berubah pada posisi (x, y).
pub struct Change {
pub:
	x    int
	y    int
	cell Cell
}

// diff_cells menghitung sel yang berubah dari prev ke next, urutan baris-major.
// Bila ukuran berbeda, semua sel next dilaporkan (repaint penuh).
pub fn diff_cells(prev &CellBuffer, next &CellBuffer) []Change {
	mut changes := []Change{}
	if prev.width != next.width || prev.height != next.height {
		for y in 0 .. next.height {
			for x in 0 .. next.width {
				changes << Change{
					x:    x
					y:    y
					cell: next.get_cell(x, y)
				}
			}
		}
		return changes
	}
	for i, cell in next.cells {
		if cell != prev.cells[i] {
			changes << Change{
				x:    i % next.width
				y:    i / next.width
				cell: cell
			}
		}
	}
	return changes
}

// draw_changes menggambar perubahan ke ctx, mengelompokkan run seb baris
// yang bersebelahan dan sewarna menjadi satu draw_text.
// Catatan: term.ui meneruskan koordinat mentah ke CUP (1-based, 0->1),
// jadi koordinat 0-based buffer harus +1 di sini.
pub fn draw_changes(mut ctx &tui.Context, changes []Change) {
	mut i := 0
	for i < changes.len {
		first := changes[i]
		mut runes := []rune{}
		mut j := i
		for j < changes.len && changes[j].y == first.y && changes[j].cell.fg == first.cell.fg
			&& changes[j].cell.bg == first.cell.bg && changes[j].cell.bold == first.cell.bold
			&& changes[j].x == first.x + (j - i) {
			runes << changes[j].cell.ch
			j++
		}
		ctx.reset()
		if first.cell.bold {
			ctx.bold()
		}
		ctx.set_color(first.cell.fg)
		ctx.set_bg_color(first.cell.bg)
		ctx.draw_text(first.x + 1, first.y + 1, runes.string())
		i = j
	}
}
