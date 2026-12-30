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
	return text_node('[' + '#'.repeat(filled) + '-'.repeat(w - filled) + ']')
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

// paint_node draws a node and its descendants into the buffer; text
// backgrounds inherit the nearest effective bg above them (from paint_bg).
pub fn paint_node(mut b CellBuffer, node &Node, inherited tui.Color) {
	effective := if node.paint_bg { node.bg } else { inherited }
	if node.paint_bg {
		b.fill_rect(node.x, node.y, node.w, node.h, Cell{
			ch: ` `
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
}
