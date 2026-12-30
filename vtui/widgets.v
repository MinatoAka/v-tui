module vtui

import term.ui as tui

// box is a container widget with a painted background (paint_bg on).
pub fn box(layout Layout, bg tui.Color, children []Node) Node {
	mut n := container_node(layout, children)
	n.bg = bg
	n.paint_bg = true
	return n
}

// text_label is a text widget with a specific fg color.
pub fn text_label(text string, fg tui.Color) Node {
	mut n := text_node(text)
	n.fg = fg
	return n
}

// progress_bar builds a text bar of width `width` inside brackets:
// '#' filled according to ratio (clamped to 0..1, rounded to nearest cell).
pub fn progress_bar(width int, ratio f64) Node {
	w := if width < 0 { 0 } else { width }
	mut r := ratio
	if r < 0 {
		r = 0
	}
	if r > 1 {
		r = 1
	}
	mut filled := int(r * f64(w) + 0.5)
	if filled > w {
		filled = w
	}
	mut n := text_node('[' + '#'.repeat(filled) + '-'.repeat(w - filled) + ']')
	n.id = 'progress'
	return n
}

// ListState is the List widget's state: items and the selected index.
pub struct ListState {
pub mut:
	items    []string
	selected int
}

// new_list_state creates a ListState from items; selected starts at 0.
pub fn new_list_state(items []string) ListState {
	return ListState{
		items:    items
		selected: 0
	}
}

// handle_key moves the selection with Up/k and Down/j (clamped, no wrap).
// It returns true when the selection changed.
pub fn (mut s ListState) handle_key(code tui.KeyCode) bool {
	if s.items.len == 0 {
		return false
	}
	mut next := s.selected
	match code {
		.down, .j {
			next++
		}
		.up, .k {
			next--
		}
		else {
			return false
		}
	}
	if next < 0 {
		next = 0
	}
	if next > s.items.len - 1 {
		next = s.items.len - 1
	}
	changed := next != s.selected
	s.selected = next
	return changed
}

// list_node builds a column Node with one row per item; the selected row
// is marked with '> ' on an indigo background.
pub fn list_node(items []string, selected int, width int) Node {
	mut rows := []Node{}
	for i, item in items {
		mut prefix := '  '
		if i == selected {
			prefix = '> '
		}
		mut row := text_node(prefix + item)
		row.id = 'item:${i}'
		if i == selected {
			row.bg = tui.Color{ r: 63, g: 81, b: 181 }
			row.paint_bg = true
		} else {
			row.fg = tui.Color{ r: 170, g: 170, b: 170 }
		}
		rows << row
	}
	return container_node(Layout{
		direction: .column
		width:     width
	}, rows)
}

// list_window_range returns the [start, end) item window of the given
// height that shows `selected`, centered when possible and clamped to
// the item bounds. Height <= 0 or an empty list yields an empty range.
pub fn list_window_range(item_count int, selected int, height int) (int, int) {
	if height <= 0 || item_count <= 0 {
		return 0, 0
	}
	if item_count <= height {
		return 0, item_count
	}
	mut start := selected - height / 2
	max_start := item_count - height
	if start < 0 {
		start = 0
	}
	if start > max_start {
		start = max_start
	}
	return start, start + height
}

// visible_range returns the window of this list state for `height` rows.
pub fn (s &ListState) visible_range(height int) (int, int) {
	return list_window_range(s.items.len, s.selected, height)
}

// list_node_window builds a scrolling List: only the `height`-row window
// around the selection is materialized (same styling as list_node).
// Height <= 0 falls back to list_node.
pub fn list_node_window(items []string, selected int, width int, height int) Node {
	if height <= 0 {
		return list_node(items, selected, width)
	}
	start, end := list_window_range(items.len, selected, height)
	mut rows := []Node{}
	for i in start .. end {
		mut prefix := '  '
		if i == selected {
			prefix = '> '
		}
		mut row := text_node(prefix + items[i])
		row.id = 'item:${i}'
		if i == selected {
			row.bg = tui.Color{ r: 63, g: 81, b: 181 }
			row.paint_bg = true
		} else {
			row.fg = tui.Color{ r: 170, g: 170, b: 170 }
		}
		rows << row
	}
	return container_node(Layout{
		direction: .column
		width:     width
	}, rows)
}

fn str_width(s string) int {
	mut w := 0
	for r in s.runes() {
		w += rune_width(r)
	}
	return w
}

// InputState is the single-line Input widget's state: text and cursor
// position (rune index, 0..len).
pub struct InputState {
pub mut:
	text   string
	cursor int
}

// handle_key applies one key event: backspace/delete erase,
// left/right/home/end move the cursor, enter is consumed unchanged,
// and text (utf8/ascii from the event) is inserted at the cursor.
// It returns true when the state changed or enter was pressed.
pub fn (mut s InputState) handle_key(code tui.KeyCode, input string) bool {
	runes := s.text.runes()
	if s.cursor < 0 {
		s.cursor = 0
	}
	if s.cursor > runes.len {
		s.cursor = runes.len
	}
	match code {
		.backspace {
			if s.cursor == 0 {
				return false
			}
			mut nr := []rune{}
			for i, r in runes {
				if i != s.cursor - 1 {
					nr << r
				}
			}
			s.text = nr.string()
			s.cursor--
			return true
		}
		.delete {
			if s.cursor >= runes.len {
				return false
			}
			mut nr := []rune{}
			for i, r in runes {
				if i != s.cursor {
					nr << r
				}
			}
			s.text = nr.string()
			return true
		}
		.left {
			if s.cursor == 0 {
				return false
			}
			s.cursor--
			return true
		}
		.right {
			if s.cursor >= runes.len {
				return false
			}
			s.cursor++
			return true
		}
		.home {
			if s.cursor == 0 {
				return false
			}
			s.cursor = 0
			return true
		}
		.end {
			if s.cursor >= runes.len {
				return false
			}
			s.cursor = runes.len
			return true
		}
		.enter {
			return true
		}
		else {
			mut ins := []rune{}
			for r in input.runes() {
				if r >= ` ` {
					ins << r
				}
			}
			if ins.len == 0 {
				return false
			}
			mut nr := []rune{}
			for i in 0 .. s.cursor {
				nr << runes[i]
			}
			for r in ins {
				nr << r
			}
			for i in s.cursor .. runes.len {
				nr << runes[i]
			}
			s.cursor += ins.len
			s.text = nr.string()
			return true
		}
	}
}

// input_node builds a text Node showing the input contents with the
// cursor '_' inserted at the cursor position.
pub fn input_node(state &InputState) Node {
	runes := state.text.runes()
	mut cursor := state.cursor
	if cursor < 0 {
		cursor = 0
	}
	if cursor > runes.len {
		cursor = runes.len
	}
	mut display := []rune{}
	for i, r in runes {
		if i == cursor {
			display << `_`
		}
		display << r
	}
	if cursor == runes.len {
		display << `_`
	}
	return text_node(display.string())
}

// input_node_width builds an Input node constrained to a `width`-column
// viewport: the visible slice always contains the cursor (shown as '_').
// Width <= 0 falls back to input_node.
pub fn input_node_width(state &InputState, width int) Node {
	if width <= 0 {
		return input_node(state)
	}
	runes := state.text.runes()
	mut cursor := state.cursor
	if cursor < 0 {
		cursor = 0
	}
	if cursor > runes.len {
		cursor = runes.len
	}
	mut display := []rune{}
	for i, r in runes {
		if i == cursor {
			display << `_`
		}
		display << r
	}
	if cursor == runes.len {
		display << `_`
	}
	if str_width(display.string()) <= width {
		return text_node(display.string())
	}
	// Expand a column window around the cursor (index `cursor` in
	// display, always the '_' marker): fill left first, then right.
	// A wide rune that would straddle an edge is excluded whole, so
	// the cursor is always visible.
	mut lo := cursor
	mut acc := 1
	for lo > 0 && acc + rune_width(display[lo - 1]) <= width {
		lo--
		acc += rune_width(display[lo])
	}
	mut hi := cursor + 1
	for hi < display.len && acc + rune_width(display[hi]) <= width {
		acc += rune_width(display[hi])
		hi++
	}
	return text_node(display[lo..hi].string())
}

// wrapped_text_node builds a column of text lines wrapped to `width`
// columns: greedy word wrap on spaces (runs of spaces collapse), with
// overlong words hard-broken by columns. Width <= 0 falls back to
// text_node.
pub fn wrapped_text_node(text string, width int) Node {
	if width <= 0 {
		return text_node(text)
	}
	mut lines := []string{}
	mut cur := []rune{}
	mut cur_w := 0
	for word in text.split(' ') {
		if word.len == 0 {
			continue
		}
		word_w := str_width(word)
		if word_w > width {
			if cur.len > 0 {
				lines << cur.string()
				cur = []rune{}
				cur_w = 0
			}
			mut chunk := []rune{}
			mut cw := 0
			for r in word.runes() {
				rw := rune_width(r)
				if rw == 0 {
					continue
				}
				if cw + rw > width {
					lines << chunk.string()
					chunk = []rune{}
					cw = 0
				}
				chunk << r
				cw += rw
			}
			cur = chunk.clone()
			cur_w = cw
			continue
		}
		if cur.len == 0 {
			cur = word.runes()
			cur_w = word_w
		} else if cur_w + 1 + word_w <= width {
			cur << ` `
			for r in word.runes() {
				cur << r
			}
			cur_w += 1 + word_w
		} else {
			lines << cur.string()
			cur = word.runes()
			cur_w = word_w
		}
	}
	if cur.len > 0 || lines.len == 0 {
		lines << cur.string()
	}
	mut nodes := []Node{}
	for line in lines {
		nodes << text_node(line)
	}
	return container_node(Layout{ direction: .column }, nodes)
}

// paint_node draws a node and its descendants into the buffer; text
// backgrounds inherit the nearest effective bg above them (from paint_bg).
pub fn paint_node(mut b CellBuffer, node &Node, inherited tui.Color) {
	effective := if node.paint_bg { node.bg } else { inherited }
	if node.paint_bg {
		b.fill_rect(node.x, node.y, node.w, node.h, Cell{
			ch: ' '
			fg: tui.Color{ r: 255, g: 255, b: 255 }
			bg: node.bg
		})
	}
	if node.text.len > 0 {
		b.set_text(node.x, node.y, node.text, node.fg, effective)
	}
	for child in node.children {
		paint_node(mut b, child, effective)
	}
	if node.ring && node.w > 0 && node.h > 0 {
		for xx in node.x .. node.x + node.w {
			b.set_cell(xx, node.y, Cell{
				ch: '-'
				fg: node.fg
				bg: effective
			})
			b.set_cell(xx, node.y + node.h - 1, Cell{
				ch: '-'
				fg: node.fg
				bg: effective
			})
		}
		for yy in node.y .. node.y + node.h {
			b.set_cell(node.x, yy, Cell{
				ch: '|'
				fg: node.fg
				bg: effective
			})
			b.set_cell(node.x + node.w - 1, yy, Cell{
				ch: '|'
				fg: node.fg
				bg: effective
			})
		}
		for cx in [node.x, node.x + node.w - 1] {
			for cy in [node.y, node.y + node.h - 1] {
				b.set_cell(cx, cy, Cell{
					ch: '+'
					fg: node.fg
					bg: effective
				})
			}
		}
	}
}
