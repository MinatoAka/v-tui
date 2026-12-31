module lowlevel

import term.ui as tui

// Cell is one screen cell: the grapheme cluster drawn there (one or
// more runes: a base rune plus combining marks, ZWJ sequences,
// variation selectors, skin tones, ...), plus its colors.
// cont=true marks the second (continuation) cell of a double-width
// grapheme; continuation cells carry an empty ch and are not drawn.
pub struct Cell {
pub mut:
	ch        string    = ' '
	fg        tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg        tui.Color
	bold      bool
	dim       bool
	italic    bool
	underline bool
	inverse   bool
	strike    bool
	cont      bool
	// link is an OSC 8 hyperlink target ('' = none); draw_changes
	// emits the hyperlink sequences around runs carrying one.
	link string
}

// blank_cell returns the default blank cell (space, white fg, black bg).
pub fn blank_cell() Cell {
	return Cell{}
}

// CellBuffer is a fixed-size, row-major cell buffer holding one frame.
pub struct CellBuffer {
pub mut:
	width  int
	height int
	cells  []Cell
}

// new_cell_buffer creates a width×height buffer filled with blank_cell.
// Negative dimensions are treated as 0.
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

// get_cell returns the cell at (x, y); out of bounds returns blank_cell.
pub fn (b &CellBuffer) get_cell(x int, y int) Cell {
	if !b.in_bounds(x, y) {
		return blank_cell()
	}
	return b.cells[y * b.width + x]
}

// rune_width returns the column width of a rune: 2 for CJK/emoji
// (fullwidth), 0 for control and combining marks, 1 otherwise.
pub fn rune_width(r rune) int {
	v := int(r)
	if v == 0 || v < 32 || (v >= 0x7f && v < 0xa0) {
		return 0
	}
	if v >= 0x300 && v <= 0x36f {
		return 0
	}
	// ZWJ, variation selectors, and emoji skin-tone modifiers never
	// occupy a column of their own (set_text merges them into the
	// previous glyph's cell).
	if v == 0x200d || (v >= 0xfe00 && v <= 0xfe0f) || (v >= 0x1f3fb && v <= 0x1f3ff) {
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

fn is_regional_indicator(r rune) bool {
	v := int(r)
	return v >= 0x1f1e6 && v <= 0x1f1ff
}

fn is_combining_mark(r rune) bool {
	v := int(r)
	return (v >= 0x300 && v <= 0x36f) || (v >= 0x483 && v <= 0x489)
		|| (v >= 0x591 && v <= 0x5bd) || (v >= 0x610 && v <= 0x61a)
		|| (v >= 0x64b && v <= 0x65f) || (v >= 0x1ab0 && v <= 0x1aff)
		|| (v >= 0x1dc0 && v <= 0x1dff) || (v >= 0x20d0 && v <= 0x20ff)
		|| (v >= 0xfe00 && v <= 0xfe0f) || (v >= 0xfe20 && v <= 0xfe2f)
		|| (v >= 0xe0100 && v <= 0xe01ef)
}

fn is_extender(r rune) bool {
	v := int(r)
	// Combining marks, skin tones, and the keycap tail U+20E3.
	return is_combining_mark(r) || (v >= 0x1f3fb && v <= 0x1f3ff) || v == 0x20e3
}

// split_graphemes splits s into grapheme clusters: a base rune plus any
// following combining marks, variation selectors, skin-tone modifiers,
// or keycap marks; regional-indicator pairs (flags); and ZWJ chains
// (base ZWJ base ...). This is a pragmatic subset of UAX #29 covering
// the sequences terminals render as one glyph.
pub fn split_graphemes(s string) []string {
	runes := s.runes()
	mut clusters := []string{}
	mut i := 0
	for i < runes.len {
		mut cluster := [runes[i]]
		i++
		if is_regional_indicator(cluster[0]) && i < runes.len && is_regional_indicator(runes[i]) {
			cluster << runes[i]
			i++
		}
		for i < runes.len {
			r := runes[i]
			if is_extender(r) {
				cluster << r
				i++
				continue
			}
			if r == `\u200d` {
				cluster << r
				i++
				if i < runes.len {
					cluster << runes[i]
					i++
				}
				continue
			}
			break
		}
		clusters << cluster.string()
	}
	return clusters
}

// grapheme_width returns the column width of one grapheme cluster:
// 2 for wide bases, ZWJ sequences, VS16 emoji presentation and
// regional-indicator pairs; 1 for a lone combining cluster; 0 for ''.
pub fn grapheme_width(g string) int {
	if g.len == 0 {
		return 0
	}
	rs := g.runes()
	for r in rs {
		if r == `\ufe0e` {
			return 1
		}
	}
	for r in rs {
		if r == `\ufe0f` || r == `\u200d` {
			return 2
		}
	}
	if rs.len >= 2 && is_regional_indicator(rs[0]) && is_regional_indicator(rs[1]) {
		return 2
	}
	w := rune_width(rs[0])
	return if w == 0 { 1 } else { w }
}

// set_cell writes the cell at (x, y); out of bounds is a no-op (clipped).
// Overwriting half of a double-width pair clears the other half to a
// space carrying the new cell's style.
pub fn (mut b CellBuffer) set_cell(x int, y int, cell Cell) {
	if !b.in_bounds(x, y) {
		return
	}
	idx := y * b.width + x
	existing := b.cells[idx]
	if !existing.cont && grapheme_width(existing.ch) == 2 && !cell.cont && grapheme_width(cell.ch) != 2 {
		if b.in_bounds(x + 1, y) && b.cells[idx + 1].cont {
			b.cells[idx + 1] = Cell{
				ch: ' '
				fg: cell.fg
				bg: cell.bg
			}
		}
	}
	if existing.cont && !cell.cont && x > 0 {
		prev := b.cells[idx - 1]
		if !prev.cont && grapheme_width(prev.ch) == 2 {
			b.cells[idx - 1] = Cell{
				ch: ' '
				fg: cell.fg
				bg: cell.bg
			}
		}
	}
	b.cells[idx] = cell
}

// set_text writes a string starting at (x, y) with a uniform fg/bg.
// The text is split into grapheme clusters (see split_graphemes);
// wide clusters occupy two cells (the second tagged cont with an
// empty ch). Clipped at the right/bottom edges (a wide cluster at
// the edge is dropped whole).
pub fn (mut b CellBuffer) set_text(x int, y int, text string, fg tui.Color, bg tui.Color) {
	b.set_text_clipped(x, y, text, fg, bg, 0, 0, b.width, b.height)
}

// set_text_clipped is set_text restricted to the rectangle
// [clip_x0, clip_y0) x [clip_x1, clip_y1): graphemes outside it are
// skipped (wide graphemes straddling an edge are dropped whole).
pub fn (mut b CellBuffer) set_text_clipped(x int, y int, text string, fg tui.Color, bg tui.Color, clip_x0 int, clip_y0 int, clip_x1 int, clip_y1 int) {
	mut cx := x
	for g in split_graphemes(text) {
		w := grapheme_width(g)
		if w == 2 {
			if b.in_bounds(cx, y) && b.in_bounds(cx + 1, y) && cx >= clip_x0 && cx + 1 < clip_x1 && y >= clip_y0 && y < clip_y1 {
				b.set_cell(cx, y, Cell{
					ch: g
					fg: fg
					bg: bg
				})
				b.set_cell(cx + 1, y, Cell{
					ch:   ''
					fg:   fg
					bg:   bg
					cont: true
				})
			}
			cx += 2
		} else {
			if cx >= clip_x0 && cx < clip_x1 && y >= clip_y0 && y < clip_y1 {
				b.set_cell(cx, y, Cell{
					ch: g
					fg: fg
					bg: bg
				})
			}
			cx++
		}
	}
}

// fill_rect fills the rectangle (x, y, w, h) with `cell`; clipped to the buffer.
pub fn (mut b CellBuffer) fill_rect(x int, y int, w int, h int, cell Cell) {
	for yy in y .. y + h {
		for xx in x .. x + w {
			b.set_cell(xx, yy, cell)
		}
	}
}

// clear fills the whole buffer with `cell`.
pub fn (mut b CellBuffer) clear(cell Cell) {
	for i in 0 .. b.cells.len {
		b.cells[i] = cell
	}
}

// clone returns a copy of the buffer (the cell slice is copied too).
pub fn (b &CellBuffer) clone() CellBuffer {
	return CellBuffer{
		width:  b.width
		height: b.height
		cells:  b.cells.clone()
	}
}

// Change is one changed cell at position (x, y).
pub struct Change {
pub:
	x    int
	y    int
	cell Cell
}

// diff_cells computes the cells that changed from prev to next, in
// row-major order. When the sizes differ, every cell of next is
// reported (full repaint).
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

// DrawRun is one maximal run of adjacent same-style changed cells on a
// row, ready to be written with a single draw_text. Continuation cells
// of wide graphemes contribute no text (the glyph spans both columns).
pub struct DrawRun {
pub:
	x         int
	y         int
	text      string
	fg        tui.Color
	bg        tui.Color
	bold      bool
	dim       bool
	italic    bool
	underline bool
	inverse   bool
	strike    bool
	link      string
}

// plan_runs groups changes into draw runs (pure; no terminal involved).
// Runs break on row change, style change, or a gap in x. Runs whose
// text would be empty (only continuation cells) are dropped.
pub fn plan_runs(changes []Change) []DrawRun {
	mut runs := []DrawRun{}
	mut i := 0
	for i < changes.len {
		first := changes[i]
		mut text := ''
		mut j := i
		for j < changes.len && changes[j].y == first.y && changes[j].cell.fg == first.cell.fg
			&& changes[j].cell.bg == first.cell.bg && changes[j].cell.bold == first.cell.bold
			&& changes[j].cell.dim == first.cell.dim && changes[j].cell.italic == first.cell.italic
			&& changes[j].cell.underline == first.cell.underline
			&& changes[j].cell.inverse == first.cell.inverse
			&& changes[j].cell.strike == first.cell.strike
			&& changes[j].cell.link == first.cell.link
			&& changes[j].x == first.x + (j - i) {
			if !changes[j].cell.cont {
				text += changes[j].cell.ch
			}
			j++
		}
		if text.len > 0 {
			runs << DrawRun{
				x:         first.x
				y:         first.y
				text:      text
				fg:        first.cell.fg
				bg:        first.cell.bg
				bold:      first.cell.bold
				dim:       first.cell.dim
				italic:    first.cell.italic
				underline: first.cell.underline
				inverse:   first.cell.inverse
				strike:    first.cell.strike
				link:      first.cell.link
			}
		}
		i = j
	}
	return runs
}

// draw_changes draws changes to ctx via plan_runs, emitting only the
// style sequences that actually change between consecutive runs
// (full reset + colors only when bold must turn off or at the start).
// Note: term.ui forwards coordinates raw to CUP (1-based, 0->1), so the
// buffer's 0-based coordinates must be +1 here. This is the sole L0
// drawing adapter; all primitive draw calls go through this function.
pub fn draw_changes(mut ctx &tui.Context, changes []Change) {
	runs := plan_runs(changes)
	mut have_style := false
	mut cur := DrawRun{}
	mut cur_link := ''
	for run in runs {
		attrs_off := (cur.bold && !run.bold) || (cur.dim && !run.dim)
			|| (cur.italic && !run.italic) || (cur.underline && !run.underline)
			|| (cur.inverse && !run.inverse) || (cur.strike && !run.strike)
		if !have_style || attrs_off {
			ctx.reset()
			ctx.set_color(run.fg)
			ctx.set_bg_color(run.bg)
			if run.bold {
				ctx.bold()
			}
			if run.dim {
				ctx.write('\x1b[2m')
			}
			if run.italic {
				ctx.write('\x1b[3m')
			}
			if run.underline {
				ctx.write('\x1b[4m')
			}
			if run.inverse {
				ctx.write('\x1b[7m')
			}
			if run.strike {
				ctx.write('\x1b[9m')
			}
		} else {
			if run.bold && !cur.bold {
				ctx.bold()
			}
			if run.dim && !cur.dim {
				ctx.write('\x1b[2m')
			}
			if run.italic && !cur.italic {
				ctx.write('\x1b[3m')
			}
			if run.underline && !cur.underline {
				ctx.write('\x1b[4m')
			}
			if run.inverse && !cur.inverse {
				ctx.write('\x1b[7m')
			}
			if run.strike && !cur.strike {
				ctx.write('\x1b[9m')
			}
			if run.fg != cur.fg {
				ctx.set_color(run.fg)
			}
			if run.bg != cur.bg {
				ctx.set_bg_color(run.bg)
			}
		}
		cur = run
		have_style = true
		if run.link != cur_link {
			if cur_link.len > 0 {
				ctx.write('\x1b]8;;\x1b\\')
			}
			if run.link.len > 0 {
				ctx.write('\x1b]8;;${run.link}\x1b\\')
			}
			cur_link = run.link
		}
		ctx.draw_text(run.x + 1, run.y + 1, run.text)
	}
	if cur_link.len > 0 {
		ctx.write('\x1b]8;;\x1b\\')
	}
	if have_style {
		ctx.reset()
	}
}
