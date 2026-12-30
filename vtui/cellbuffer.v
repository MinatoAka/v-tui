module vtui

import term.ui as tui

// Cell adalah satu sel layar: rune yang digambar beserta warnanya.
// cont=true menandai sel lanjutan kedua dari rune double-width (CJK/emoji);
// sel cont tidak digambar sebagai glyph tersendiri oleh renderer.
pub struct Cell {
pub mut:
	ch   rune      = ` `
	fg   tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg   tui.Color
	bold bool
	cont bool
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

// rune_width mengembalikan lebar kolom sebuah rune: 2 untuk CJK/emoji
// (fullwidth), 0 untuk kontrol dan combining marks, 1 lainnya.
pub fn rune_width(r rune) int {
	v := int(r)
	if v == 0 || v < 32 || (v >= 0x7f && v < 0xa0) {
		return 0
	}
	if v >= 0x300 && v <= 0x36f {
		return 0
	}
	if (v >= 0x1100 && v <= 0x115f) || v == 0x2329 || v == 0x232a
		|| (v >= 0x2e80 && v <= 0x303e) || (v >= 0x3041 && v <= 0xa4cf)
		|| (v >= 0xac00 && v <= 0xd7a3) || (v >= 0xf900 && v <= 0xfaff)
		|| (v >= 0xfe10 && v <= 0xfe19) || (v >= 0xfe30 && v <= 0xfe6f)
		|| (v >= 0xff00 && v <= 0xff60) || (v >= 0xffe0 && v <= 0xffe6)
		|| (v >= 0x1f300 && v <= 0x1f64f) || (v >= 0x1f680 && v <= 0x1f6ff)
		|| (v >= 0x1f900 && v <= 0x1f9ff) || (v >= 0x20000 && v <= 0x3fffd) {
		return 2
	}
	return 1
}

// set_cell menulis sel di (x, y); di luar batas adalah no-op (clip).
// Menimpa separuh pasangan double-width membersihkan separuh lainnya
// menjadi spasi dengan gaya sel baru.
pub fn (mut b CellBuffer) set_cell(x int, y int, cell Cell) {
	if !b.in_bounds(x, y) {
		return
	}
	idx := y * b.width + x
	existing := b.cells[idx]
	if !existing.cont && rune_width(existing.ch) == 2 && !cell.cont && rune_width(cell.ch) != 2 {
		if b.in_bounds(x + 1, y) && b.cells[idx + 1].cont {
			b.cells[idx + 1] = Cell{
				ch: ` `
				fg: cell.fg
				bg: cell.bg
			}
		}
	}
	if existing.cont && !cell.cont && x > 0 {
		prev := b.cells[idx - 1]
		if !prev.cont && rune_width(prev.ch) == 2 {
			b.cells[idx - 1] = Cell{
				ch: ` `
				fg: cell.fg
				bg: cell.bg
			}
		}
	}
	b.cells[idx] = cell
}

// set_text menulis string mulai (x, y) dengan fg/bg seragam. Rune
// double-width memakai dua sel (kedua bertanda cont); rune lebar-0
// dilewati. Ter-clip di tepi kanan/bawah (rune wide di tepi dibuang utuh).
pub fn (mut b CellBuffer) set_text(x int, y int, text string, fg tui.Color, bg tui.Color) {
	mut cx := x
	for ch in text.runes() {
		w := rune_width(ch)
		if w == 0 {
			continue
		}
		if w == 2 {
			if b.in_bounds(cx, y) && b.in_bounds(cx + 1, y) {
				b.set_cell(cx, y, Cell{
					ch: ch
					fg: fg
					bg: bg
				})
				b.set_cell(cx + 1, y, Cell{
					ch:   ` `
					fg:   fg
					bg:   bg
					cont: true
				})
			}
			cx += 2
		} else {
			b.set_cell(cx, y, Cell{
				ch: ch
				fg: fg
				bg: bg
			})
			cx++
		}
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
			// Sel lanjutan rune wide tidak ikut digambar: glyph wide sudah
			// menempati dua kolom di terminal.
			if !changes[j].cell.cont {
				runes << changes[j].cell.ch
			}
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
