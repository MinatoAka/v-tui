module vtui

import vtui.lowlevel as ll

// Cell is the low-level cell type, defined in the lowlevel submodule
// since 1.0. This alias keeps vtui.Cell working for code that walks
// a painted buffer (e.g. SelectionState).
pub type Cell = ll.Cell

// CellBuffer is the low-level frame buffer type, defined in the
// lowlevel submodule since 1.0. This alias keeps vtui.CellBuffer
// working wherever Stable signatures reference a buffer (e.g.
// SelectionState.text). Creating and painting buffers directly is
// low-level API: use v_tui.vtui.lowlevel.
pub type CellBuffer = ll.CellBuffer

// rune_width returns the column width of a rune: 2 for CJK/emoji
// (fullwidth), 0 for control and combining marks, 1 otherwise.
pub fn rune_width(r rune) int {
	return ll.rune_width(r)
}

// split_graphemes splits s into grapheme clusters: a base rune plus
// any following combining marks, variation selectors, skin-tone
// modifiers, or keycap marks; regional-indicator pairs (flags); and
// ZWJ chains the sequences terminals render as one glyph.
pub fn split_graphemes(s string) []string {
	return ll.split_graphemes(s)
}

// grapheme_width returns the column width of one grapheme cluster:
// 2 for wide clusters (CJK, most emoji, regional-indicator pairs);
// 1 for a lone combining cluster; 0 for ''.
pub fn grapheme_width(g string) int {
	return ll.grapheme_width(g)
}

fn snapshot_row_cells(b &CellBuffer, y int) []Cell {
	mut cells := []Cell{}
	for x in 0 .. b.width {
		cells << b.get_cell(x, y)
	}
	mut end := cells.len
	for end > 0 {
		c := cells[end - 1]
		if c.cont || c.ch != ' ' {
			break
		}
		end--
	}
	return cells[..end]
}

// snapshot_text renders a painted buffer as plain text rows
// joined by '\n' (trailing spaces trimmed per row) — the
// machine-checkable "photograph" of a frame for automated
// display tests, like tmux capture-pane without the tmux.
pub fn snapshot_text(b &CellBuffer) string {
	mut rows := []string{}
	for y in 0 .. b.height {
		mut row := []rune{}
		for c in snapshot_row_cells(b, y) {
			if c.cont {
				continue
			}
			if c.ch.len > 0 {
				for r in c.ch.runes() {
					row << r
				}
			} else {
				row << ` `
			}
		}
		rows << row.string()
	}
	return rows.join('\n')
}

// snapshot_ansi renders a painted buffer as ANSI-colored text
// rows: same layout as snapshot_text, with SGR truecolor/attribute
// codes per style run and OSC 8 sequences around linked cells.
pub fn snapshot_ansi(b &CellBuffer) string {
	mut rows := []string{}
	for y in 0 .. b.height {
		mut line := ''
		mut cur_key := ''
		mut open_link := ''
		for c in snapshot_row_cells(b, y) {
			if c.cont {
				continue
			}
			ch := if c.ch.len > 0 { c.ch } else { ' ' }
			key := '${c.fg.r},${c.fg.g},${c.fg.b}|${c.bg.r},${c.bg.g},${c.bg.b}|${c.bold}|${c.dim}|${c.italic}|${c.underline}|${c.inverse}|${c.strike}|${c.link}'
			if key != cur_key {
				line += '\x1b[0m'
				if open_link.len > 0 {
					line += '\x1b]8;;\x1b\\'
					open_link = ''
				}
				mut codes := ['38;2;${c.fg.r};${c.fg.g};${c.fg.b}', '48;2;${c.bg.r};${c.bg.g};${c.bg.b}']
				if c.bold {
					codes << '1'
				}
				if c.dim {
					codes << '2'
				}
				if c.italic {
					codes << '3'
				}
				if c.underline {
					codes << '4'
				}
				if c.inverse {
					codes << '7'
				}
				if c.strike {
					codes << '9'
				}
				line += '\x1b[' + codes.join(';') + 'm'
				if c.link.len > 0 {
					line += '\x1b]8;;${c.link}\x1b\\'
					open_link = c.link
				}
				cur_key = key
			}
			line += ch
		}
		line += '\x1b[0m'
		if open_link.len > 0 {
			line += '\x1b]8;;\x1b\\'
		}
		rows << line
	}
	return rows.join('\n')
}
