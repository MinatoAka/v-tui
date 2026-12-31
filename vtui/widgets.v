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

// FocusState tracks the focused node as an index into the focusable
// nodes of the current tree (focusable_nodes order). It tolerates
// trees rebuilt every frame: the index is clamped into range on each
// access, and cycling wraps around.
pub struct FocusState {
pub mut:
	index int
}

// current returns the currently focused node, or none when the tree
// has no focusable nodes.
pub fn (mut f FocusState) current(root &Node) ?&Node {
	nodes := focusable_nodes(root)
	if nodes.len == 0 {
		return none
	}
	if f.index < 0 {
		f.index = 0
	}
	if f.index >= nodes.len {
		f.index = nodes.len - 1
	}
	return nodes[f.index]
}

// next advances focus to the following focusable node (wrapping) and
// returns it, or none when there are no focusable nodes.
pub fn (mut f FocusState) next(root &Node) ?&Node {
	nodes := focusable_nodes(root)
	if nodes.len == 0 {
		return none
	}
	f.index = (f.index + 1) % nodes.len
	return nodes[f.index]
}

// prev moves focus to the preceding focusable node (wrapping) and
// returns it, or none when there are no focusable nodes.
pub fn (mut f FocusState) prev(root &Node) ?&Node {
	nodes := focusable_nodes(root)
	if nodes.len == 0 {
		return none
	}
	f.index = (f.index - 1 + nodes.len) % nodes.len
	return nodes[f.index]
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
	mut n := container_node(Layout{
		direction: .column
		width:     width
	}, rows)
	n.focusable = true
	n.id = 'list'
	return n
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
	mut n := container_node(Layout{
		direction: .column
		width:     width
	}, rows)
	n.focusable = true
	n.id = 'list'
	return n
}

fn str_width(s string) int {
	mut w := 0
	for g in split_graphemes(s) {
		w += grapheme_width(g)
	}
	return w
}

fn join_clusters(clusters []string) string {
	mut s := ''
	for c in clusters {
		s += c
	}
	return s
}

// InputState is the single-line Input widget's state: text and cursor
// position as a grapheme-cluster index (0..cluster count), so cursor
// movement and deletion never split a cluster (combining sequences,
// ZWJ emoji, flags stay whole).
pub struct InputState {
pub mut:
	text   string
	cursor int
}

// handle_key applies one key event: backspace/delete erase whole
// grapheme clusters, left/right/home/end move by cluster, enter is
// consumed unchanged, and text (utf8/ascii from the event) is inserted
// at the cursor as whole clusters. It returns true when the state
// changed or enter was pressed.
pub fn (mut s InputState) handle_key(code tui.KeyCode, input string) bool {
	clusters := split_graphemes(s.text)
	if s.cursor < 0 {
		s.cursor = 0
	}
	if s.cursor > clusters.len {
		s.cursor = clusters.len
	}
	match code {
		.backspace {
			if s.cursor == 0 {
				return false
			}
			mut nc := []string{}
			for i, c in clusters {
				if i != s.cursor - 1 {
					nc << c
				}
			}
			s.text = join_clusters(nc)
			s.cursor--
			return true
		}
		.delete {
			if s.cursor >= clusters.len {
				return false
			}
			mut nc := []string{}
			for i, c in clusters {
				if i != s.cursor {
					nc << c
				}
			}
			s.text = join_clusters(nc)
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
			if s.cursor >= clusters.len {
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
			if s.cursor >= clusters.len {
				return false
			}
			s.cursor = clusters.len
			return true
		}
		.enter {
			return true
		}
		else {
			// Filter control runes, then insert whole clusters.
			mut filtered := []rune{}
			for r in input.runes() {
				if r >= ` ` {
					filtered << r
				}
			}
			if filtered.len == 0 {
				return false
			}
			ins := split_graphemes(filtered.string())
			mut nc := []string{}
			for i in 0 .. s.cursor {
				nc << clusters[i]
			}
			for c in ins {
				nc << c
			}
			for i in s.cursor .. clusters.len {
				nc << clusters[i]
			}
			s.cursor += ins.len
			s.text = join_clusters(nc)
			return true
		}
	}
}

fn display_clusters(state &InputState) ([]string, int) {
	clusters := split_graphemes(state.text)
	mut cursor := state.cursor
	if cursor < 0 {
		cursor = 0
	}
	if cursor > clusters.len {
		cursor = clusters.len
	}
	mut display := []string{}
	for i, c in clusters {
		if i == cursor {
			display << '_'
		}
		display << c
	}
	if cursor == clusters.len {
		display << '_'
	}
	return display, cursor
}

// input_node builds a text Node showing the input contents with the
// cursor '_' inserted at the cursor's grapheme position.
pub fn input_node(state &InputState) Node {
	display, _ := display_clusters(state)
	mut n := text_node(join_clusters(display))
	n.focusable = true
	n.id = 'input'
	return n
}

// input_node_width builds an Input node constrained to a `width`-column
// viewport: the visible slice always contains the cursor (shown as '_').
// Width <= 0 falls back to input_node.
pub fn input_node_width(state &InputState, width int) Node {
	if width <= 0 {
		return input_node(state)
	}
	display, cursor := display_clusters(state)
	mut total_w := 0
	for g in display {
		total_w += grapheme_width(g)
	}
	if total_w <= width {
		mut n := text_node(join_clusters(display))
		n.focusable = true
		n.id = 'input'
		return n
	}
	// Expand a column window around the cursor cluster (index `cursor`
	// in display, always the '_' marker): fill left first, then right.
	// A wide grapheme that would straddle an edge is excluded whole,
	// so the cursor is always visible.
	mut lo := cursor
	mut acc := 1
	for lo > 0 && acc + grapheme_width(display[lo - 1]) <= width {
		lo--
		acc += grapheme_width(display[lo])
	}
	mut hi := cursor + 1
	for hi < display.len && acc + grapheme_width(display[hi]) <= width {
		acc += grapheme_width(display[hi])
		hi++
	}
	mut wn := text_node(join_clusters(display[lo..hi]))
	wn.focusable = true
	wn.id = 'input'
	return wn
}

// input_cursor_screen_pos returns the absolute buffer position of the
// input's real cursor for a laid-out tree, to drive App's visible
// cursor (show_cursor). It locates the 'input' node and offsets by the
// widths of the grapheme clusters before the cursor. Accurate for
// plain input_node trees; viewport-windowed nodes may differ when
// scrolled. Returns (0, 0) when no input node exists.
pub fn input_cursor_screen_pos(root &Node, state &InputState) (int, int) {
	node := find_by_id(root, 'input') or { return 0, 0 }
	clusters := split_graphemes(state.text)
	mut cursor := state.cursor
	if cursor < 0 {
		cursor = 0
	}
	if cursor > clusters.len {
		cursor = clusters.len
	}
	mut dx := 0
	for i in 0 .. cursor {
		dx += grapheme_width(clusters[i])
	}
	return node.x + dx, node.y
}

fn text_lines(text string) []string {
	return text.split('\n')
}

fn line_graphemes(line string) []string {
	return split_graphemes(line)
}

fn join_lines(lines []string) string {
	return lines.join('\n')
}

// TextareaState is the multi-line Textarea widget's state: text plus a
// cursor as (line, grapheme column). All editing stays grapheme-whole.
pub struct TextareaState {
pub mut:
	text        string
	cursor_line int
	cursor_col  int
}

// handle_key applies one key event to the textarea: enter inserts a
// line break, backspace/delete erase whole graphemes (merging lines at
// boundaries), arrows/home/end move by grapheme (up/down clamp the
// column to the target line). Text input (one event chunk, may contain
// newlines from paste) is inserted at the cursor. Returns true when
// the state changed or enter was pressed.
pub fn (mut s TextareaState) handle_key(code tui.KeyCode, input string) bool {
	mut lines := text_lines(s.text)
	if s.cursor_line < 0 {
		s.cursor_line = 0
	}
	if s.cursor_line >= lines.len {
		s.cursor_line = lines.len - 1
	}
	mut cur_line_clusters := line_graphemes(lines[s.cursor_line])
	if s.cursor_col < 0 {
		s.cursor_col = 0
	}
	if s.cursor_col > cur_line_clusters.len {
		s.cursor_col = cur_line_clusters.len
	}
	mut changed := true
	match code {
		.backspace {
			if s.cursor_col > 0 {
				mut nc := []string{}
				for i, c in cur_line_clusters {
					if i != s.cursor_col - 1 {
						nc << c
					}
				}
				cur_line_clusters = nc.clone()
				s.cursor_col--
			} else if s.cursor_line > 0 {
				prev_len := line_graphemes(lines[s.cursor_line - 1]).len
				mut merged := line_graphemes(lines[s.cursor_line - 1])
				for c in cur_line_clusters {
					merged << c
				}
				lines.delete(s.cursor_line)
				s.cursor_line--
				s.cursor_col = prev_len
				lines[s.cursor_line] = join_clusters(merged)
				s.text = join_lines(lines)
				return true
			} else {
				return false
			}
		}
		.delete {
			if s.cursor_col < cur_line_clusters.len {
				mut nc := []string{}
				for i, c in cur_line_clusters {
					if i != s.cursor_col {
						nc << c
					}
				}
				cur_line_clusters = nc.clone()
			} else if s.cursor_line < lines.len - 1 {
				next := line_graphemes(lines[s.cursor_line + 1])
				mut merged := cur_line_clusters.clone()
				for c in next {
					merged << c
				}
				lines.delete(s.cursor_line + 1)
				lines[s.cursor_line] = join_clusters(merged)
				s.text = join_lines(lines)
				return true
			} else {
				return false
			}
		}
		else {
			changed = s.textarea_edit(code, input)
			if !changed {
				return false
			}
			// textarea_edit already rewrote s.text from its own line
			// model; nothing else to synchronize here.
			return true
		}
	}
	lines[s.cursor_line] = join_clusters(cur_line_clusters)
	s.text = join_lines(lines)
	return changed
}

fn (mut s TextareaState) textarea_edit(code tui.KeyCode, input string) bool {
	// Navigation and insertion operate on a fresh line/cluster model;
	// backspace/delete are handled by handle_key itself.
	mut lines := text_lines(s.text)
	if s.cursor_line >= lines.len {
		s.cursor_line = lines.len - 1
	}
	match code {
		.left {
			if s.cursor_col > 0 {
				s.cursor_col--
				return true
			}
			if s.cursor_line > 0 {
				s.cursor_line--
				s.cursor_col = line_graphemes(lines[s.cursor_line]).len
				return true
			}
			return false
		}
		.right {
			cur_len := line_graphemes(lines[s.cursor_line]).len
			if s.cursor_col < cur_len {
				s.cursor_col++
				return true
			}
			if s.cursor_line < lines.len - 1 {
				s.cursor_line++
				s.cursor_col = 0
				return true
			}
			return false
		}
		.up {
			if s.cursor_line == 0 {
				return false
			}
			s.cursor_line--
			target_len := line_graphemes(lines[s.cursor_line]).len
			if s.cursor_col > target_len {
				s.cursor_col = target_len
			}
			return true
		}
		.down {
			if s.cursor_line >= lines.len - 1 {
				return false
			}
			s.cursor_line++
			target_len := line_graphemes(lines[s.cursor_line]).len
			if s.cursor_col > target_len {
				s.cursor_col = target_len
			}
			return true
		}
		.home {
			if s.cursor_col == 0 {
				return false
			}
			s.cursor_col = 0
			return true
		}
		.end {
			cur_len := line_graphemes(lines[s.cursor_line]).len
			if s.cursor_col == cur_len {
				return false
			}
			s.cursor_col = cur_len
			return true
		}
		.enter {
			cur := line_graphemes(lines[s.cursor_line])
			mut left := []string{}
			mut right := []string{}
			for i, c in cur {
				if i < s.cursor_col {
					left << c
				} else {
					right << c
				}
			}
			lines[s.cursor_line] = join_clusters(left)
			lines.insert(s.cursor_line + 1, join_clusters(right))
			s.cursor_line++
			s.cursor_col = 0
			s.text = join_lines(lines)
			return true
		}
		else {
			mut filtered := []rune{}
			for r in input.runes() {
				if r == `\n` || r >= ` ` {
					filtered << r
				}
			}
			if filtered.len == 0 {
				return false
			}
			// Insert chunk by chunk, splitting lines on '\n' (paste).
			mut first_seg := true
			for seg in filtered.string().split('\n') {
				if !first_seg {
					// newline separator between segments: break line
					cur := line_graphemes(lines[s.cursor_line])
					mut left := []string{}
					mut right := []string{}
					for i, c in cur {
						if i < s.cursor_col {
							left << c
						} else {
							right << c
						}
					}
					lines[s.cursor_line] = join_clusters(left)
					lines.insert(s.cursor_line + 1, join_clusters(right))
					s.cursor_line++
					s.cursor_col = 0
				}
				first_seg = false
				if seg.len == 0 {
					continue
				}
				cur := line_graphemes(lines[s.cursor_line])
				ins := split_graphemes(seg)
				mut nc := []string{}
				for i in 0 .. s.cursor_col {
					nc << cur[i]
				}
				for c in ins {
					nc << c
				}
				for i in s.cursor_col .. cur.len {
					nc << cur[i]
				}
				lines[s.cursor_line] = join_clusters(nc)
				s.cursor_col += ins.len
			}
			s.text = join_lines(lines)
			return true
		}
	}
}

// textarea_visible_start returns the first visible line index for a
// viewport of `height` lines: the cursor line is kept inside by
// anchoring the window's bottom at the cursor when scrolled down,
// and at the top otherwise.
pub fn textarea_visible_start(state &TextareaState, height int) int {
	if height <= 0 {
		return 0
	}
	line_count := text_lines(state.text).len
	if line_count <= height {
		return 0
	}
	mut start := state.cursor_line - height + 1
	if start < 0 {
		start = 0
	}
	max_start := line_count - height
	if start > max_start {
		start = max_start
	}
	return start
}

// textarea_display_line renders one line with the '_' cursor marker
// inserted at the cursor column when this is the cursor line.
fn textarea_display_line(line string, is_cursor_line bool, cursor_col int) string {
	if !is_cursor_line {
		return line
	}
	clusters := split_graphemes(line)
	mut col := cursor_col
	if col < 0 {
		col = 0
	}
	if col > clusters.len {
		col = clusters.len
	}
	mut display := []string{}
	for i, c in clusters {
		if i == col {
			display << '_'
		}
		display << c
	}
	if col == clusters.len {
		display << '_'
	}
	return join_clusters(display)
}

// textarea_node builds a multi-line Textarea node: a column of the
// visible `height` lines (window keeps the cursor line visible) with
// the '_' cursor marker on the cursor line. The container carries
// explicit width/height; lines longer than width paint past the edge
// (no horizontal scrolling in this MVP).
pub fn textarea_node(state &TextareaState, width int, height int) Node {
	mut eff_h := height
	if eff_h <= 0 {
		eff_h = 1
	}
	lines := text_lines(state.text)
	start := textarea_visible_start(state, eff_h)
	mut end := start + eff_h
	if end > lines.len {
		end = lines.len
	}
	mut rows := []Node{}
	for i in start .. end {
		rows << text_node(textarea_display_line(lines[i], i == state.cursor_line,
			state.cursor_col))
	}
	mut n := container_node(Layout{
		direction: .column
		width:     width
		height:    eff_h
	}, rows)
	n.focusable = true
	n.id = 'textarea'
	return n
}

// textarea_cursor_screen_pos returns the absolute buffer position of
// the textarea's real cursor for a laid-out tree (see
// input_cursor_screen_pos); (0, 0) when no textarea node exists.
pub fn textarea_cursor_screen_pos(root &Node, state &TextareaState) (int, int) {
	node := find_by_id(root, 'textarea') or { return 0, 0 }
	lines := text_lines(state.text)
	start := textarea_visible_start(state, node.h)
	mut row := state.cursor_line - start
	if row < 0 {
		row = 0
	}
	if row >= node.h {
		row = node.h - 1
	}
	clusters := line_graphemes(lines[state.cursor_line])
	mut col := state.cursor_col
	if col > clusters.len {
		col = clusters.len
	}
	mut dx := 0
	for i in 0 .. col {
		dx += grapheme_width(clusters[i])
	}
	return node.x + dx, node.y + row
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

// span_node creates a leaf node painting styled spans left-to-right;
// its intrinsic width is the sum of the spans' grapheme widths.
pub fn span_node(spans []Span) Node {
	mut w := 0
	for s in spans {
		w += str_width(s.text)
	}
	return Node{
		intrinsic_width:  w
		intrinsic_height: 1
		spans:            spans
	}
}

fn apply_text_attrs(mut b CellBuffer, x int, y int, width_cols int, bold bool, dim bool, italic bool, underline bool, inverse bool, strike bool) {
	if !(bold || dim || italic || underline || inverse || strike) {
		return
	}
	for k in 0 .. width_cols {
		mut c := b.get_cell(x + k, y)
		c.bold = bold
		c.dim = dim
		c.italic = italic
		c.underline = underline
		c.inverse = inverse
		c.strike = strike
		b.set_cell(x + k, y, c)
	}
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
	mut total_w := 0
	if node.spans.len > 0 {
		for s in node.spans {
			total_w += str_width(s.text)
		}
	} else {
		total_w = str_width(node.text)
	}
	mut dx0 := 0
	if node.text_align == .center {
		dx0 = clamp_nonneg(node.w - total_w) / 2
	} else if node.text_align == .right {
		dx0 = clamp_nonneg(node.w - total_w)
	}
	if node.spans.len > 0 {
		mut dx := dx0
		for span in node.spans {
			if span.text.len == 0 {
				continue
			}
			sfg := if span.has_fg { span.fg } else { node.fg }
			sbg := if span.has_bg { span.bg } else { effective }
			b.set_text(node.x + dx, node.y, span.text, sfg, sbg)
			apply_text_attrs(mut b, node.x + dx, node.y, str_width(span.text),
				node.bold || span.bold, node.dim || span.dim,
				node.italic || span.italic, node.underline || span.underline,
				node.inverse || span.inverse, node.strike || span.strike)
			dx += str_width(span.text)
		}
	} else if node.text.len > 0 {
		b.set_text(node.x + dx0, node.y, node.text, node.fg, effective)
		apply_text_attrs(mut b, node.x + dx0, node.y, total_w,
			node.bold, node.dim, node.italic, node.underline, node.inverse, node.strike)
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
