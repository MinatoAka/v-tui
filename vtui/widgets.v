module vtui

import math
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

fn srgb_to_linear(c int) f64 {
	v := f64(c) / 255.0
	if v <= 0.04045 {
		return v / 12.92
	}
	return math.pow((v + 0.055) / 1.055, 2.4)
}

// contrast_fg picks black or white text for readability on `bg`,
// whichever has the higher WCAG contrast ratio against it.
pub fn contrast_fg(bg tui.Color) tui.Color {
	lum := 0.2126 * srgb_to_linear(bg.r) + 0.7152 * srgb_to_linear(bg.g) + 0.0722 * srgb_to_linear(bg.b)
	contrast_black := (lum + 0.05) / 0.05
	contrast_white := 1.05 / (lum + 0.05)
	if contrast_white >= contrast_black {
		return tui.Color{ r: 255, g: 255, b: 255 }
	}
	return tui.Color{ r: 0, g: 0, b: 0 }
}

// colorize_node wraps any node (typically a text node) with the
// given fg/bg colors without changing its content. Span payloads
// keep their own per-span colors where set.
pub fn colorize_node(node Node, fg tui.Color, bg tui.Color) Node {
	mut n := node
	n.fg = fg
	n.bg = bg
	n.paint_bg = true
	return n
}

// colorize_auto is colorize_node with the foreground chosen
// automatically for contrast against `bg` (see contrast_fg).
pub fn colorize_auto(node Node, bg tui.Color) Node {
	return colorize_node(node, contrast_fg(bg), bg)
}

// colorize_theme is colorize_node with the theme's fg/bg.
pub fn colorize_theme(node Node, theme Theme) Node {
	return colorize_node(node, theme.fg, theme.bg)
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

// SliderState is an interactive range widget's state: a value within
// [min, max], optionally snapped to `step` above min (step <= 0 means
// continuous). Keyboard: Left/Down decreases, Right/Up increases,
// Home/End jump to the ends, PageUp/PageDown move by (max-min)/10.
pub struct SliderState {
pub mut:
	value f64
	min   f64
	max   f64 = 1
	step  f64
}

// new_slider_state creates a slider over [min, max] starting at value
// (clamped and snapped like set_value).
pub fn new_slider_state(min f64, max f64, step f64, value f64) SliderState {
	mut s := SliderState{
		min:   min
		max:   max
		step:  step
		value: min
	}
	s.set_value(value)
	return s
}

// ratio returns the value normalized to 0..1 (0 when max <= min).
pub fn (s &SliderState) ratio() f64 {
	if s.max <= s.min {
		return 0
	}
	mut r := (s.value - s.min) / (s.max - s.min)
	if r < 0 {
		r = 0
	}
	if r > 1 {
		r = 1
	}
	return r
}

// set_value clamps to [min, max] and snaps to the step grid from min
// when step > 0. It returns true when the value changed.
pub fn (mut s SliderState) set_value(v f64) bool {
	mut nv := v
	if nv < s.min {
		nv = s.min
	}
	if nv > s.max {
		nv = s.max
	}
	if s.step > 0 {
		nv = s.min + f64(int((nv - s.min) / s.step + 0.5)) * s.step
		if nv > s.max {
			nv = s.max
		}
		if nv < s.min {
			nv = s.min
		}
	}
	changed := nv != s.value
	s.value = nv
	return changed
}

// adjust moves the value by delta (through set_value).
pub fn (mut s SliderState) adjust(delta f64) bool {
	return s.set_value(s.value + delta)
}

fn (s &SliderState) effective_step() f64 {
	if s.step > 0 {
		return s.step
	}
	return (s.max - s.min) / 100.0
}

// handle_key applies arrows/Home/End/PageUp/PageDown to the value.
pub fn (mut s SliderState) handle_key(code tui.KeyCode) bool {
	span := s.max - s.min
	match code {
		.left, .down {
			return s.adjust(-s.effective_step())
		}
		.right, .up {
			return s.adjust(s.effective_step())
		}
		.home {
			return s.set_value(s.min)
		}
		.end {
			return s.set_value(s.max)
		}
		.page_up {
			return s.adjust(span / 10.0)
		}
		.page_down {
			return s.adjust(-span / 10.0)
		}
		else {
			return false
		}
	}
}

// handle_mouse sets the value from a click/drag on the slider track:
// x is the event's 0-based column, box_x the track's first cell (the
// '['), width the total node width including brackets.
pub fn (mut s SliderState) handle_mouse(e &tui.Event, box_x int, width int) bool {
	if e.typ != .mouse_down && e.typ != .mouse_drag {
		return false
	}
	inner := width - 2
	if inner <= 0 {
		return false
	}
	mut ratio := f64(e.x - box_x - 1) / f64(inner)
	if ratio < 0 {
		ratio = 0
	}
	if ratio > 1 {
		ratio = 1
	}
	return s.set_value(s.min + ratio * (s.max - s.min))
}

// slider_node builds the slider's bar (like progress_bar at the
// state's ratio) as a focusable node with id 'slider'.
pub fn slider_node(state &SliderState, width int) Node {
	inner := if width < 2 { 0 } else { width - 2 }
	mut n := progress_bar(inner, state.ratio())
	n.id = 'slider'
	n.focusable = true
	return n
}

fn truncate_cols(s string, width int) string {
	if width <= 0 {
		return ''
	}
	mut out := ''
	mut w := 0
	for g in split_graphemes(s) {
		gw := grapheme_width(g)
		if w + gw > width {
			break
		}
		out += g
		w += gw
	}
	return out
}

// table_node builds a simple table: a bold header row, a separator
// row, then one row per entry, with columns separated by a single
// space. col_widths fixes column widths (> 0); missing/short entries
// fall back to the widest cell in that column. Cell text is truncated
// to its column width (grapheme-safe). Row entries shorter than the
// header are padded with empty cells; extra cells are ignored.
pub fn table_node(headers []string, rows [][]string, col_widths []int) Node {
	ncols := headers.len
	mut widths := []int{len: ncols}
	for i in 0 .. ncols {
		if i < col_widths.len && col_widths[i] > 0 {
			widths[i] = col_widths[i]
		} else {
			mut mw := str_width(headers[i])
			for row in rows {
				if i < row.len {
					rw := str_width(row[i])
					if rw > mw {
						mw = rw
					}
				}
			}
			widths[i] = mw
		}
	}
	mut cells := []Node{}
	mut total_w := 0
	for i, htxt in headers {
		mut cell := text_node(truncate_cols(htxt, widths[i]))
		cell.layout.width = widths[i]
		cell.bold = true
		cells << cell
		total_w += widths[i]
	}
	if ncols > 1 {
		total_w += ncols - 1
	}
	mut children := []Node{}
	children << container_node(Layout{
		direction: .row
		gap:       1
		width:     total_w
	}, cells)
	children << text_node('─'.repeat(total_w))
	for row in rows {
		mut rcells := []Node{}
		for i in 0 .. ncols {
			txt := if i < row.len { truncate_cols(row[i], widths[i]) } else { '' }
			mut cell := text_node(txt)
			cell.layout.width = widths[i]
			rcells << cell
		}
		children << container_node(Layout{
			direction: .row
			gap:       1
			width:     total_w
		}, rcells)
	}
	mut n := container_node(Layout{ direction: .column }, children)
	n.id = 'table'
	return n
}

fn default_spinner_frames() []string {
	return ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏']
}

// SpinnerState is a loading spinner's state: animation frame index into
// `frames` (empty means the default braille set) plus an active flag.
pub struct SpinnerState {
pub mut:
	frames []string
	frame  int
	active bool = true
}

// new_spinner creates an active spinner at frame 0 with default frames.
pub fn new_spinner() SpinnerState {
	return SpinnerState{
		frames: default_spinner_frames()
	}
}

fn (s &SpinnerState) spinner_frames() []string {
	return if s.frames.len > 0 { s.frames } else { default_spinner_frames() }
}

// current returns the current frame symbol ('' when inactive).
pub fn (s &SpinnerState) current() string {
	if !s.active {
		return ''
	}
	frames := s.spinner_frames()
	if frames.len == 0 {
		return ''
	}
	return frames[s.frame % frames.len]
}

// advance moves to the next frame and returns its symbol ('' when
// inactive, without moving).
pub fn (mut s SpinnerState) advance() string {
	if !s.active {
		return ''
	}
	frames := s.spinner_frames()
	if frames.len == 0 {
		return ''
	}
	s.frame = (s.frame + 1) % frames.len
	return frames[s.frame]
}

// spinner_node builds the spinner's text node ('<frame> <label>').
// Inactive spinners render just the label. Id 'spinner'.
pub fn spinner_node(state &SpinnerState, label string) Node {
	sym := state.current()
	mut text := label
	if sym.len > 0 {
		text = sym + ' ' + label
	}
	mut n := text_node(text)
	n.id = 'spinner'
	return n
}

// TabsState is a tab strip's state: labels and the selected index.
pub struct TabsState {
pub mut:
	labels   []string
	selected int
}

// new_tabs_state creates a TabsState over labels, selected index 0.
pub fn new_tabs_state(labels []string) TabsState {
	return TabsState{
		labels:   labels
		selected: 0
	}
}

// handle_key moves the selection with Right/l and Left/h (wrapping).
// It returns true when the selection changed.
pub fn (mut s TabsState) handle_key(code tui.KeyCode) bool {
	if s.labels.len == 0 {
		return false
	}
	old := s.selected
	match code {
		.right, .l {
			s.selected = (s.selected + 1) % s.labels.len
		}
		.left, .h {
			s.selected = (s.selected - 1 + s.labels.len) % s.labels.len
		}
		else {
			return false
		}
	}
	return s.selected != old
}

// set_selected clamps into range; returns true when it changed.
pub fn (mut s TabsState) set_selected(i int) bool {
	if s.labels.len == 0 {
		return false
	}
	mut v := i
	if v < 0 {
		v = 0
	}
	if v > s.labels.len - 1 {
		v = s.labels.len - 1
	}
	changed := v != s.selected
	s.selected = v
	return changed
}

// tabs_node builds the tab strip row: the selected label is bold on
// indigo, others dim; each label node carries id 'tab:<index>'.
// The container is focusable with id 'tabs'.
pub fn tabs_node(state &TabsState) Node {
	return tabs_node_t(state, default_theme())
}

// tabs_node_t is tabs_node with an explicit theme for selection colors.
pub fn tabs_node_t(state &TabsState, theme Theme) Node {
	mut cells := []Node{}
	for i, label in state.labels {
		mut cell := text_node(label)
		cell.id = 'tab:${i}'
		if i == state.selected {
			cell.bg = theme.accent
			cell.fg = theme.accent_fg
			cell.paint_bg = true
			cell.bold = true
		} else {
			cell.fg = theme.dim_fg
		}
		cells << cell
	}
	mut n := container_node(Layout{
		direction: .row
		gap:       1
	}, cells)
	n.focusable = true
	n.id = 'tabs'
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

// handle_key applies Tab/Shift-Tab focus cycling for a key event:
// Tab moves forward, Shift-Tab backward (wrapping). It returns the
// newly focused node, or none when the event is not a Tab key or the
// tree has no focusable nodes.
pub fn (mut f FocusState) handle_key(root &Node, e &tui.Event) ?&Node {
	if e.typ != .key_down || e.code != .tab {
		return none
	}
	if e.modifiers.has(.shift) {
		return f.prev(root)
	}
	return f.next(root)
}

// list_node builds a column Node with one row per item; the selected row
// is marked with '> ' on an indigo background.
pub fn list_node(items []string, selected int, width int) Node {
	return list_node_t(items, selected, width, default_theme())
}

// list_node_t is list_node with an explicit theme for selection colors.
pub fn list_node_t(items []string, selected int, width int, theme Theme) Node {
	mut rows := []Node{}
	for i, item in items {
		mut prefix := '  '
		if i == selected {
			prefix = '> '
		}
		mut row := text_node(prefix + item)
		row.id = 'item:${i}'
		if i == selected {
			row.bg = theme.accent
			row.fg = theme.accent_fg
			row.paint_bg = true
		} else {
			row.fg = theme.dim_fg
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
	return list_node_window_t(items, selected, width, height, default_theme())
}

// list_node_window_t is list_node_window with an explicit theme.
pub fn list_node_window_t(items []string, selected int, width int, height int, theme Theme) Node {
	if height <= 0 {
		return list_node_t(items, selected, width, theme)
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
			row.bg = theme.accent
			row.fg = theme.accent_fg
			row.paint_bg = true
		} else {
			row.fg = theme.dim_fg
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

fn word_left_index(clusters []string, cursor int) int {
	mut i := cursor
	for i > 0 && clusters[i - 1] == ' ' {
		i--
	}
	for i > 0 && clusters[i - 1] != ' ' {
		i--
	}
	return i
}

fn word_right_index(clusters []string, cursor int) int {
	mut i := cursor
	for i < clusters.len && clusters[i] == ' ' {
		i++
	}
	for i < clusters.len && clusters[i] != ' ' {
		i++
	}
	return i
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

// handle_key_ex is handle_key plus modifier shortcuts: Ctrl/Alt+Left
// and Ctrl/Right word jumps (Alt+B/F likewise), Ctrl+W delete word
// back, Ctrl+U delete to start, Ctrl+A/E home/end. Without the
// relevant modifiers it delegates to handle_key unchanged.
pub fn (mut s InputState) handle_key_ex(code tui.KeyCode, input string, ctrl bool, alt bool) bool {
	clusters := split_graphemes(s.text)
	if s.cursor < 0 {
		s.cursor = 0
	}
	if s.cursor > clusters.len {
		s.cursor = clusters.len
	}
	if ((ctrl || alt) && code == .left) || (alt && code == .b) {
		target := word_left_index(clusters, s.cursor)
		changed := target != s.cursor
		s.cursor = target
		return changed
	}
	if ((ctrl || alt) && code == .right) || (alt && code == .f) {
		target := word_right_index(clusters, s.cursor)
		changed := target != s.cursor
		s.cursor = target
		return changed
	}
	if ctrl && code == .w {
		target := word_left_index(clusters, s.cursor)
		if target == s.cursor {
			return false
		}
		mut nc := []string{}
		for i, c in clusters {
			if i < target || i >= s.cursor {
				nc << c
			}
		}
		s.text = join_clusters(nc)
		s.cursor = target
		return true
	}
	if ctrl && code == .u {
		if s.cursor == 0 {
			return false
		}
		mut nc := []string{}
		for i in s.cursor .. clusters.len {
			nc << clusters[i]
		}
		s.text = join_clusters(nc)
		s.cursor = 0
		return true
	}
	if ctrl && code == .a {
		changed := s.cursor != 0
		s.cursor = 0
		return changed
	}
	if ctrl && code == .e {
		changed := s.cursor != clusters.len
		s.cursor = clusters.len
		return changed
	}
	return s.handle_key(code, input)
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

// handle_key_ex is handle_key plus modifier word operations within
// the cursor line: Ctrl/Alt+Left/Right (Alt+B/F) word jumps, Ctrl+W
// delete word back, Ctrl+U delete to line start, Ctrl+A/E home/end.
pub fn (mut s TextareaState) handle_key_ex(code tui.KeyCode, input string, ctrl bool, alt bool) bool {
	mut lines := text_lines(s.text)
	if s.cursor_line < 0 {
		s.cursor_line = 0
	}
	if s.cursor_line >= lines.len {
		s.cursor_line = lines.len - 1
	}
	cur := line_graphemes(lines[s.cursor_line])
	if s.cursor_col < 0 {
		s.cursor_col = 0
	}
	if s.cursor_col > cur.len {
		s.cursor_col = cur.len
	}
	if ((ctrl || alt) && code == .left) || (alt && code == .b) {
		target := word_left_index(cur, s.cursor_col)
		changed := target != s.cursor_col
		s.cursor_col = target
		return changed
	}
	if ((ctrl || alt) && code == .right) || (alt && code == .f) {
		target := word_right_index(cur, s.cursor_col)
		changed := target != s.cursor_col
		s.cursor_col = target
		return changed
	}
	if ctrl && code == .w {
		target := word_left_index(cur, s.cursor_col)
		if target == s.cursor_col {
			return false
		}
		mut nc := []string{}
		for i, c in cur {
			if i < target || i >= s.cursor_col {
				nc << c
			}
		}
		lines[s.cursor_line] = join_clusters(nc)
		s.text = join_lines(lines)
		s.cursor_col = target
		return true
	}
	if ctrl && code == .u {
		if s.cursor_col == 0 {
			return false
		}
		mut nc := []string{}
		for i in s.cursor_col .. cur.len {
			nc << cur[i]
		}
		lines[s.cursor_line] = join_clusters(nc)
		s.text = join_lines(lines)
		s.cursor_col = 0
		return true
	}
	if ctrl && code == .a {
		changed := s.cursor_col != 0
		s.cursor_col = 0
		return changed
	}
	if ctrl && code == .e {
		changed := s.cursor_col != cur.len
		s.cursor_col = cur.len
		return changed
	}
	return s.handle_key(code, input)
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

// SelectionState tracks a mouse text selection over the rendered
// buffer: anchor on mouse_down, extend on drag, keep on release.
// Coordinates are 0-based buffer cells (App-normalized events).
pub struct SelectionState {
pub mut:
	has       bool
	selecting bool
	start_x   int
	start_y   int
	end_x     int
	end_y     int
}

// handle_mouse advances the selection for down/drag/up events.
// Returns true when the selection changed.
pub fn (mut s SelectionState) handle_mouse(e &tui.Event) bool {
	match e.typ {
		.mouse_down {
			s.has = true
			s.selecting = true
			s.start_x = e.x
			s.start_y = e.y
			s.end_x = e.x
			s.end_y = e.y
			return true
		}
		.mouse_drag {
			if !s.selecting {
				return false
			}
			changed := e.x != s.end_x || e.y != s.end_y
			s.end_x = e.x
			s.end_y = e.y
			return changed
		}
		.mouse_up {
			if s.selecting {
				s.selecting = false
				return true
			}
			return false
		}
		else {
			return false
		}
	}
}

// rect returns the normalized (x0, y0, x1, y1) bounds, end exclusive.
pub fn (s &SelectionState) rect() (int, int, int, int) {
	x0 := if s.start_x < s.end_x { s.start_x } else { s.end_x }
	y0 := if s.start_y < s.end_y { s.start_y } else { s.end_y }
	x1 := if s.start_x > s.end_x { s.start_x } else { s.end_x }
	y1 := if s.start_y > s.end_y { s.start_y } else { s.end_y }
	return x0, y0, x1 + 1, y1 + 1
}

// text extracts the selected graphemes from a painted buffer, lines
// trimmed at the right and joined with '\n' (leading/trailing empty
// lines dropped). Returns '' when nothing is selected.
pub fn (s &SelectionState) text(b &CellBuffer) string {
	if !s.has {
		return ''
	}
	x0, y0, x1, y1 := s.rect()
	mut lines := []string{}
	for y in y0 .. y1 {
		mut line := ''
		for x in x0 .. x1 {
			c := b.get_cell(x, y)
			if !c.cont {
				line += c.ch
			}
		}
		lines << line.trim_right(' ')
	}
	for lines.len > 0 && lines.first() == '' {
		lines.delete(0)
	}
	for lines.len > 0 && lines.last() == '' {
		lines.delete(lines.len - 1)
	}
	return lines.join('\n')
}

// ScrollState is a ScrollBox's scroll position (content cells hidden
// at the top/left). Offsets are clamped on every scroll operation.
// dragging/drag_offset track an in-progress scrollbar thumb drag.
pub struct ScrollState {
pub mut:
	offset_x    int
	offset_y    int
	dragging    bool
	drag_offset int
}

// scroll_by moves the offsets by (dx, dy) clamped to
// [0, max(0, content - view)] per axis; returns true when it moved.
pub fn (mut s ScrollState) scroll_by(dx int, dy int, content_w int, content_h int, view_w int, view_h int) bool {
	mut nx := s.offset_x + dx
	mut ny := s.offset_y + dy
	max_x := content_w - view_w
	max_y := content_h - view_h
	if nx < 0 {
		nx = 0
	}
	if ny < 0 {
		ny = 0
	}
	if max_x >= 0 && nx > max_x {
		nx = max_x
	}
	if max_y >= 0 && ny > max_y {
		ny = max_y
	}
	changed := nx != s.offset_x || ny != s.offset_y
	s.offset_x = nx
	s.offset_y = ny
	return changed
}

// handle_wheel applies a mouse_scroll event (3 cells per notch) via
// scroll_by; returns true when the position moved.
pub fn (mut s ScrollState) handle_wheel(e &tui.Event, content_w int, content_h int, view_w int, view_h int) bool {
	match e.direction {
		.down { return s.scroll_by(0, 3, content_w, content_h, view_w, view_h) }
		.up { return s.scroll_by(0, -3, content_w, content_h, view_w, view_h) }
		.right { return s.scroll_by(3, 0, content_w, content_h, view_w, view_h) }
		.left { return s.scroll_by(-3, 0, content_w, content_h, view_w, view_h) }
		else { return false }
	}
}

// handle_mouse applies a mouse event over a scrollbox whose rect
// starts at (box_x, box_y) with viewport view_w×view_h over content of
// content_w×content_h: wheel scrolls (handle_wheel), pressing the
// scrollbar thumb grabs it, dragging moves the offset (inverting
// scrollbar_geometry), pressing the track outside the thumb pages
// toward the press, and releasing ends the drag. Returns true when
// the position changed (or a drag was grabbed/released).
pub fn (mut s ScrollState) handle_mouse(e &tui.Event, box_x int, box_y int, content_w int, content_h int, view_w int, view_h int) bool {
	if e.typ == .mouse_scroll {
		return s.handle_wheel(e, content_w, content_h, view_w, view_h)
	}
	track_x := box_x + view_w - 1
	on_track := e.x == track_x && e.y >= box_y && e.y < box_y + view_h
	thumb_start, thumb_len := scrollbar_geometry(content_h, view_h, s.offset_y)
	max_off := content_h - view_h
	if e.typ == .mouse_down && on_track {
		rel := e.y - box_y
		if rel >= thumb_start && rel < thumb_start + thumb_len {
			s.dragging = true
			s.drag_offset = rel - thumb_start
			return true
		}
		if rel < thumb_start {
			return s.scroll_by(0, -view_h, content_w, content_h, view_w, view_h)
		}
		return s.scroll_by(0, view_h, content_w, content_h, view_w, view_h)
	}
	if e.typ == .mouse_drag && s.dragging {
		if max_off <= 0 || view_h - thumb_len <= 0 {
			return false
		}
		mut want_start := e.y - box_y - s.drag_offset
		if want_start < 0 {
			want_start = 0
		}
		if want_start > view_h - thumb_len {
			want_start = view_h - thumb_len
		}
		new_off := want_start * max_off / (view_h - thumb_len)
		changed := new_off != s.offset_y
		s.offset_y = new_off
		return changed
	}
	if e.typ == .mouse_up && s.dragging {
		s.dragging = false
		return true
	}
	return false
}

// scrollbar_geometry returns (thumb_start, thumb_len) in track cells
// for a viewport of view_h cells over content_h cells of content at
// scroll offset offset_y. Content that fits shows a full-track thumb.
pub fn scrollbar_geometry(content_h int, view_h int, offset_y int) (int, int) {
	if view_h <= 0 {
		return 0, 0
	}
	if content_h <= view_h {
		return 0, view_h
	}
	mut thumb_len := view_h * view_h / content_h
	if thumb_len < 1 {
		thumb_len = 1
	}
	max_off := content_h - view_h
	mut thumb_start := 0
	if max_off > 0 {
		thumb_start = (view_h - thumb_len) * offset_y / max_off
	}
	return thumb_start, thumb_len
}

// scrollbox_node builds a clipped viewport of width×height over
// content children scrolled by `state` (content_w/content_h are the
// content's full size, used for clamping geometry and the scrollbar
// on the right edge). The container is focusable with id 'scrollbox'
// and clips its subtree to its rect.
pub fn scrollbox_node(children []Node, width int, height int, state &ScrollState, content_w int, content_h int) Node {
	mut wrapper := container_node(Layout{ direction: .column }, children)
	wrapper.layout.absolute = true
	wrapper.layout.offset_x = -state.offset_x
	wrapper.layout.offset_y = -state.offset_y
	thumb_start, thumb_len := scrollbar_geometry(content_h, height, state.offset_y)
	mut bar_rows := []Node{}
	for r in 0 .. height {
		ch := if r >= thumb_start && r < thumb_start + thumb_len { '█' } else { '│' }
		mut row := text_node(ch)
		row.id = 'scrollbar'
		bar_rows << row
	}
	mut bar := container_node(Layout{ direction: .column }, bar_rows)
	bar.layout.absolute = true
	bar.layout.offset_x = width - 1
	bar.layout.offset_y = 0
	bar.id = 'scrollbar'
	mut n := container_node(Layout{
		direction: .column
		width:     width
		height:    height
	}, [wrapper, bar])
	n.clip = true
	n.focusable = true
	n.id = 'scrollbox'
	_ = content_w
	return n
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

struct WrapToken {
	text  string
	style Span
	brk   bool
}

fn same_span_style(a Span, b Span) bool {
	return a.fg == b.fg && a.bg == b.bg && a.has_fg == b.has_fg && a.has_bg == b.has_bg
		&& a.bold == b.bold && a.dim == b.dim && a.italic == b.italic
		&& a.underline == b.underline && a.inverse == b.inverse && a.strike == b.strike
		&& a.link == b.link
}

fn flush_wrap_line(mut lines [][]WrapToken, mut cur []WrapToken) {
	lines << cur.clone()
	cur = []
}

// wrapped_spans_node word-wraps styled spans to `width` columns,
// preserving every span's style (fg/bg/attrs/link) across line
// breaks: greedy wrap on spaces (runs collapse), explicit '\n'
// forces a break, overlong words hard-break by grapheme columns.
// Adjacent tokens with identical style merge into one span per
// line. Width <= 0 falls back to span_node(spans).
pub fn wrapped_spans_node(spans []Span, width int) Node {
	if width <= 0 {
		return span_node(spans)
	}
	mut tokens := []WrapToken{}
	for sp in spans {
		parts := sp.text.split('\n')
		for pi, part in parts {
			if pi > 0 {
				tokens << WrapToken{
					style: sp
					brk:   true
				}
			}
			for word in part.split(' ') {
				if word.len == 0 {
					continue
				}
				tokens << WrapToken{
					text:  word
					style: sp
				}
			}
		}
	}
	mut lines := [][]WrapToken{}
	mut cur := []WrapToken{}
	mut cur_w := 0
	for tok in tokens {
		if tok.brk {
			flush_wrap_line(mut lines, mut cur)
			cur_w = 0
			continue
		}
		word_w := str_width(tok.text)
		if word_w > width {
			if cur.len > 0 {
				flush_wrap_line(mut lines, mut cur)
				cur_w = 0
			}
			mut chunk := ''
			mut cw := 0
			for g in split_graphemes(tok.text) {
				gw := grapheme_width(g)
				if gw > 0 && cw + gw > width {
					lines << [WrapToken{
						text:  chunk
						style: tok.style
					}]
					chunk = ''
					cw = 0
				}
				chunk += g
				cw += gw
			}
			if chunk.len > 0 {
				cur << WrapToken{
					text:  chunk
					style: tok.style
				}
				cur_w = cw
			}
			continue
		}
		if cur.len == 0 {
			cur << tok
			cur_w = word_w
		} else if cur_w + 1 + word_w <= width {
			cur << WrapToken{
				text:  ' '
				style: cur[cur.len - 1].style
			}
			cur << tok
			cur_w += 1 + word_w
		} else {
			flush_wrap_line(mut lines, mut cur)
			cur << tok
			cur_w = word_w
		}
	}
	if cur.len > 0 || lines.len == 0 {
		flush_wrap_line(mut lines, mut cur)
	}
	mut nodes := []Node{}
	for line in lines {
		mut mspans := []Span{}
		for tok in line {
			if mspans.len > 0 && same_span_style(mspans[mspans.len - 1], tok.style) {
				mspans[mspans.len - 1].text += tok.text
			} else {
				mut s := tok.style
				s.text = tok.text
				mspans << s
			}
		}
		nodes << span_node(mspans)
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

fn apply_text_attrs(mut b CellBuffer, x int, y int, width_cols int, bold bool, dim bool, italic bool, underline bool, inverse bool, strike bool, clip_x0 int, clip_y0 int, clip_x1 int, clip_y1 int) {
	if !(bold || dim || italic || underline || inverse || strike) {
		return
	}
	for k in 0 .. width_cols {
		if x + k < clip_x0 || x + k >= clip_x1 || y < clip_y0 || y >= clip_y1 {
			continue
		}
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
	paint_clip(mut b, node, inherited, 0, 0, b.width, b.height)
}

fn paint_clip(mut b CellBuffer, node &Node, inherited tui.Color, clip_x0 int, clip_y0 int, clip_x1 int, clip_y1 int) {
	// Effective clip for this subtree: intersect with the node rect
	// when the node clips its children to itself.
	mut cx0 := clip_x0
	mut cy0 := clip_y0
	mut cx1 := clip_x1
	mut cy1 := clip_y1
	if node.clip {
		if node.x > cx0 {
			cx0 = node.x
		}
		if node.y > cy0 {
			cy0 = node.y
		}
		if node.x + node.w < cx1 {
			cx1 = node.x + node.w
		}
		if node.y + node.h < cy1 {
			cy1 = node.y + node.h
		}
	}
	effective := if node.paint_bg { node.bg } else { inherited }
	if node.paint_bg {
		fx0 := if node.x > cx0 { node.x } else { cx0 }
		fy0 := if node.y > cy0 { node.y } else { cy0 }
		fx1 := if node.x + node.w < cx1 { node.x + node.w } else { cx1 }
		fy1 := if node.y + node.h < cy1 { node.y + node.h } else { cy1 }
		if fx1 > fx0 && fy1 > fy0 {
			b.fill_rect(fx0, fy0, fx1 - fx0, fy1 - fy0, Cell{
				ch: ' '
				fg: tui.Color{ r: 255, g: 255, b: 255 }
				bg: node.bg
			})
		}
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
			b.set_text_clipped(node.x + dx, node.y, span.text, sfg, sbg, cx0, cy0, cx1, cy1)
			apply_text_attrs(mut b, node.x + dx, node.y, str_width(span.text),
				node.bold || span.bold, node.dim || span.dim,
				node.italic || span.italic, node.underline || span.underline,
				node.inverse || span.inverse, node.strike || span.strike,
				cx0, cy0, cx1, cy1)
			if span.link.len > 0 {
				for k in 0 .. str_width(span.text) {
					if node.x + dx + k >= cx0 && node.x + dx + k < cx1 && node.y >= cy0 && node.y < cy1 {
						mut c := b.get_cell(node.x + dx + k, node.y)
						c.link = span.link
						b.set_cell(node.x + dx + k, node.y, c)
					}
				}
			}
			dx += str_width(span.text)
		}
	} else if node.text.len > 0 {
		b.set_text_clipped(node.x + dx0, node.y, node.text, node.fg, effective, cx0, cy0, cx1, cy1)
		apply_text_attrs(mut b, node.x + dx0, node.y, total_w,
			node.bold, node.dim, node.italic, node.underline, node.inverse, node.strike,
			cx0, cy0, cx1, cy1)
	}
	for child in node.children {
		paint_clip(mut b, child, effective, cx0, cy0, cx1, cy1)
	}
	if node.ring {
		draw_ring_clip(mut b, node, effective, cx0, cy0, cx1, cy1)
	}
}

// paint_ring draws the focus border around node's rect into b (full
// buffer clip), using the node's fg and the given effective bg. The
// border expands one cell outside the rect so the node's own
// content (notably one-row nodes such as tab strips) stays visible.
pub fn paint_ring(mut b CellBuffer, node &Node, effective tui.Color) {
	draw_ring_clip(mut b, node, effective, 0, 0, b.width, b.height)
}

fn draw_ring_clip(mut b CellBuffer, node &Node, effective tui.Color, cx0 int, cy0 int, cx1 int, cy1 int) {
	if node.w <= 0 || node.h <= 0 {
		return
	}
	ex0 := node.x - 1
	ey0 := node.y - 1
	ex1 := node.x + node.w
	ey1 := node.y + node.h
	rx0 := if ex0 > cx0 { ex0 } else { cx0 }
	ry0 := if ey0 > cy0 { ey0 } else { cy0 }
	rx1 := if ex1 + 1 < cx1 { ex1 + 1 } else { cx1 }
	ry1 := if ey1 + 1 < cy1 { ey1 + 1 } else { cy1 }
	if ey0 >= cy0 && ey0 < cy1 {
		for xx in rx0 .. rx1 {
			b.set_cell(xx, ey0, Cell{
				ch: '-'
				fg: node.fg
				bg: effective
			})
		}
	}
	if ey1 >= cy0 && ey1 < cy1 {
		for xx in rx0 .. rx1 {
			b.set_cell(xx, ey1, Cell{
				ch: '-'
				fg: node.fg
				bg: effective
			})
		}
	}
	if ex0 >= cx0 && ex0 < cx1 {
		for yy in ry0 .. ry1 {
			b.set_cell(ex0, yy, Cell{
				ch: '|'
				fg: node.fg
				bg: effective
			})
		}
	}
	if ex1 >= cx0 && ex1 < cx1 {
		for yy in ry0 .. ry1 {
			b.set_cell(ex1, yy, Cell{
				ch: '|'
				fg: node.fg
				bg: effective
			})
		}
	}
	for cx in [ex0, ex1] {
		for cy in [ey0, ey1] {
			if cx >= cx0 && cx < cx1 && cy >= cy0 && cy < cy1 {
				b.set_cell(cx, cy, Cell{
					ch: '+'
					fg: node.fg
					bg: effective
				})
			}
		}
	}
}

// sparkline_node builds a one-row sparkline of `data` rescaled to
// `width` columns with block ramp characters. Empty data renders a
// blank row. Id 'sparkline'.
pub fn sparkline_node(data []f64, width int) Node {
	return sparkline_node_t(data, width, default_theme())
}

// sparkline_node_t is sparkline_node colored with the theme accent.
pub fn sparkline_node_t(data []f64, width int, theme Theme) Node {
	w := if width < 0 { 0 } else { width }
	blocks := ['▁', '▂', '▃', '▄', '▅', '▆', '▇', '█']
	mut text := ''
	if data.len == 0 || w == 0 {
		text = ' '.repeat(w)
	} else {
		mut minv := data[0]
		mut maxv := data[0]
		for v in data {
			if v != v {
				continue
			}
			if v < minv {
				minv = v
			}
			if v > maxv {
				maxv = v
			}
		}
		for i in 0 .. w {
			mut idx := int((f64(i) + 0.5) * f64(data.len) / f64(w))
			if idx > data.len - 1 {
				idx = data.len - 1
			}
			v := data[idx]
			mut lvl := 3
			if maxv > minv && v == v {
				lvl = int((v - minv) / (maxv - minv) * 7.0 + 0.5)
				if lvl < 0 {
					lvl = 0
				}
				if lvl > 7 {
					lvl = 7
				}
			}
			text += blocks[lvl]
		}
	}
	mut n := span_node([
		Span{
			text:   text
			fg:     theme.accent
			has_fg: true
		},
	])
	n.id = 'sparkline'
	return n
}

fn braille_plot_bit(dx int, dy int) u32 {
	// dy is 0..3 top-to-bottom within the cell, dx is 0 (left) or 1.
	mut table := [[u32(0x01), u32(0x08)], [u32(0x02), u32(0x10)], [u32(0x04), u32(0x20)],
		[u32(0x40), u32(0x80)]]
	return table[dy][dx]
}

// chart_rows renders the first `count` points of `data` (of `total`
// points the full series will have) into `height` braille rows of
// `width` columns. X positions always scale over `total` so an
// animated reveal grows left-to-right within the full width.
fn chart_rows(data []f64, total int, count int, width int, height int) []string {
	mut rows := []string{}
	if width <= 0 || height <= 0 {
		return rows
	}
	mut bits := []u32{}
	for _ in 0 .. width * height {
		bits << 0
	}
	if count > 0 && data.len > 0 {
		cols := width * 2
		drows := height * 4
		mut minv := 0.0
		mut maxv := 0.0
		mut have_valid := false
		for i in 0 .. count {
			v := data[i]
			if v != v {
				continue
			}
			if !have_valid {
				minv = v
				maxv = v
				have_valid = true
			} else {
				if v < minv {
					minv = v
				}
				if v > maxv {
					maxv = v
				}
			}
		}
		mut prevx := 0
		mut prevy := 0
		mut have_prev := false
		for i in 0 .. count {
			v := data[i]
			if v != v {
				have_prev = false
				continue
			}
			x := if total <= 1 { 0 } else { int(f64(i) * f64(cols - 1) / f64(total - 1) + 0.5) }
			mut yb := 0
			if maxv > minv {
				yb = int((v - minv) / (maxv - minv) * f64(drows - 1) + 0.5)
			} else {
				yb = drows / 2
			}
			y := (drows - 1) - yb
			if have_prev {
				mut dx := x - prevx
				if dx < 0 {
					dx = -dx
				}
				mut dy := y - prevy
				if dy < 0 {
					dy = -dy
				}
				steps := if dx > dy { dx } else { dy }
				if steps == 0 {
					bits[(y / 4) * width + (x / 2)] |= braille_plot_bit(x % 2, y % 4)
				} else {
					for s in 0 .. steps + 1 {
						px := int(f64(prevx) + f64(x - prevx) * f64(s) / f64(steps) + 0.5)
						py := int(f64(prevy) + f64(y - prevy) * f64(s) / f64(steps) + 0.5)
						if px >= 0 && px < cols && py >= 0 && py < drows {
							bits[(py / 4) * width + (px / 2)] |= braille_plot_bit(px % 2, py % 4)
						}
					}
				}
			} else {
				bits[(y / 4) * width + (x / 2)] |= braille_plot_bit(x % 2, y % 4)
			}
			prevx = x
			prevy = y
			have_prev = true
		}
	}
	for cy in 0 .. height {
		mut row := []rune{}
		for cx in 0 .. width {
			b := bits[cy * width + cx]
			if b == 0 {
				row << ` `
			} else {
				row << rune(0x2800 + int(b))
			}
		}
		rows << row.string()
	}
	return rows
}

fn chart_container(rows []string, theme Theme) Node {
	mut nodes := []Node{}
	for row in rows {
		nodes << span_node([
			Span{
				text:   row
				fg:     theme.accent
				has_fg: true
				bold:   true
			},
		])
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.id = 'chart'
	return n
}

// chart_node builds a braille line chart of `data` at width×height
// cells, colored with the default theme accent. Empty data renders
// blank rows. Id 'chart'.
pub fn chart_node(data []f64, width int, height int) Node {
	return chart_node_t(data, width, height, default_theme())
}

// chart_node_t is chart_node colored with an explicit theme.
pub fn chart_node_t(data []f64, width int, height int, theme Theme) Node {
	return chart_container(chart_rows(data, data.len, data.len, width, height), theme)
}

// ChartState is an animated chart's reveal progress (0.0..1.0). Drive
// it from App.on_tick: advance() per frame, the eased fraction of
// the series is drawn left-to-right.
pub struct ChartState {
pub mut:
	reveal f64
}

// new_chart_state creates a ChartState at reveal 0 (nothing drawn).
pub fn new_chart_state() ChartState {
	return ChartState{}
}

// set_reveal clamps and sets the raw reveal progress (0.0..1.0).
pub fn (mut s ChartState) set_reveal(v f64) {
	mut nv := v
	if nv < 0 {
		nv = 0
	}
	if nv > 1 {
		nv = 1
	}
	s.reveal = nv
}

// advance moves the reveal forward by one frame step (1/20) and
// returns the new raw progress.
pub fn (mut s ChartState) advance() f64 {
	s.set_reveal(s.reveal + 0.05)
	return s.reveal
}

// chart_state_node builds the chart for the state's current eased
// reveal fraction. Id 'chart'.
pub fn chart_state_node(state &ChartState, data []f64, width int, height int) Node {
	return chart_state_node_t(state, data, width, height, default_theme())
}

// chart_state_node_t is chart_state_node with an explicit theme.
pub fn chart_state_node_t(state &ChartState, data []f64, width int, height int, theme Theme) Node {
	eased := ease_out_cubic(state.reveal)
	mut count := int(eased * f64(data.len) + 0.5)
	if state.reveal > 0 && count < 1 && data.len > 0 {
		count = 1
	}
	if count > data.len {
		count = data.len
	}
	return chart_container(chart_rows(data, data.len, count, width, height), theme)
}

// gauge_node builds a labeled gauge: dim label, accent-filled bar,
// and a percentage readout. `ratio` is clamped to 0..1. Id 'gauge'.
pub fn gauge_node(label string, ratio f64, width int) Node {
	return gauge_node_t(label, ratio, width, default_theme())
}

// gauge_node_t is gauge_node with an explicit theme.
pub fn gauge_node_t(label string, ratio f64, width int, theme Theme) Node {
	mut r := ratio
	if r < 0 {
		r = 0
	}
	if r > 1 {
		r = 1
	}
	pct := int(r * 100.0 + 0.5)
	pct_text := ' ${pct}%'
	mut label_text := ''
	if label.len > 0 {
		label_text = label + ' '
	}
	barw := width - label_text.len - pct_text.len
	w := if barw < 0 { 0 } else { barw }
	filled := int(r * f64(w) + 0.5)
	mut spans := []Span{}
	if label_text.len > 0 {
		spans << Span{
			text:   label_text
			fg:     theme.dim_fg
			has_fg: true
		}
	}
	spans << Span{
		text:   '█'.repeat(filled) + '░'.repeat(w - filled)
		fg:     theme.accent
		has_fg: true
		bold:   true
	}
	spans << Span{
		text:   pct_text
		fg:     theme.fg
		has_fg: true
	}
	mut n := span_node(spans)
	n.id = 'gauge'
	return n
}

// CheckboxState is a checkbox's checked state. Keyboard: Space or
// Enter toggles.
pub struct CheckboxState {
pub mut:
	checked bool
}

// new_checkbox_state creates a CheckboxState with the given value.
pub fn new_checkbox_state(checked bool) CheckboxState {
	return CheckboxState{
		checked: checked
	}
}

// toggle flips the checked state.
pub fn (mut s CheckboxState) toggle() {
	s.checked = !s.checked
}

// handle_key toggles on Space/Enter and returns true when handled.
pub fn (mut s CheckboxState) handle_key(code tui.KeyCode) bool {
	if code == .space || code == .enter {
		s.toggle()
		return true
	}
	return false
}

// checkbox_node builds '[x] label' (checked, accent bold) or
// '[ ] label' (dim). The node is focusable with id 'checkbox'.
pub fn checkbox_node(state &CheckboxState, label string) Node {
	return checkbox_node_t(state, label, default_theme())
}

// checkbox_node_t is checkbox_node with an explicit theme.
pub fn checkbox_node_t(state &CheckboxState, label string, theme Theme) Node {
	mark := if state.checked { '[x]' } else { '[ ]' }
	mut n := text_node('${mark} ${label}')
	if state.checked {
		n.fg = theme.accent
		n.bold = true
	} else {
		n.fg = theme.dim_fg
	}
	n.focusable = true
	n.id = 'checkbox'
	return n
}

// RadioGroupState is a radio group's options and selected index.
// Keyboard: Up/k and Down/j move the selection (clamped, no wrap).
pub struct RadioGroupState {
pub mut:
	options  []string
	selected int
}

// new_radio_group creates a RadioGroupState; selected is clamped.
pub fn new_radio_group(options []string, selected int) RadioGroupState {
	mut sel := selected
	if sel < 0 {
		sel = 0
	}
	if options.len > 0 && sel > options.len - 1 {
		sel = options.len - 1
	}
	return RadioGroupState{
		options:  options
		selected: sel
	}
}

// handle_key moves the selection with Up/k and Down/j (clamped). It
// returns true when the selection changed.
pub fn (mut s RadioGroupState) handle_key(code tui.KeyCode) bool {
	mut v := s.selected
	if code == .up || code == .k {
		v--
	} else if code == .down || code == .j {
		v++
	} else {
		return false
	}
	return s.set_selected(v)
}

// set_selected clamps and sets the selection; true when it changed.
pub fn (mut s RadioGroupState) set_selected(i int) bool {
	mut v := i
	if v < 0 {
		v = 0
	}
	if s.options.len > 0 && v > s.options.len - 1 {
		v = s.options.len - 1
	}
	changed := v != s.selected
	s.selected = v
	return changed
}

// radio_group_node builds one '(●) option' / '( ) option' row per
// option (selected in accent bold, others dim). The container is
// focusable with id 'radiogroup'.
pub fn radio_group_node(state &RadioGroupState) Node {
	return radio_group_node_t(state, default_theme())
}

// radio_group_node_t is radio_group_node with an explicit theme.
pub fn radio_group_node_t(state &RadioGroupState, theme Theme) Node {
	mut nodes := []Node{}
	for i, opt in state.options {
		mut row := text_node('( ) ${opt}')
		if i == state.selected {
			row = text_node('(●) ${opt}')
			row.fg = theme.accent
			row.bold = true
		} else {
			row.fg = theme.dim_fg
		}
		nodes << row
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.focusable = true
	n.id = 'radiogroup'
	return n
}

fn lerp_color(a tui.Color, b tui.Color, t f64) tui.Color {
	mut tt := t
	if tt < 0 {
		tt = 0
	}
	if tt > 1 {
		tt = 1
	}
	mix := fn [tt] (x int, y int) int {
		v := int(f64(x) + (f64(y) - f64(x)) * tt + 0.5)
		if v < 0 {
			return 0
		}
		if v > 255 {
			return 255
		}
		return v
	}
	return tui.Color{
		r: mix(a.r, b.r)
		g: mix(a.g, b.g)
		b: mix(a.b, b.b)
	}
}

fn truncate_graphemes(s string, max_cols int) string {
	if max_cols <= 0 {
		return ''
	}
	mut out := ''
	mut w := 0
	for g in split_graphemes(s) {
		gw := grapheme_width(g)
		if w + gw > max_cols {
			break
		}
		out += g
		w += gw
	}
	return out
}

fn pad_to_width(s string, cols int) string {
	w := str_width(s)
	if w >= cols {
		return s
	}
	return s + ' '.repeat(cols - w)
}

// ToastState is a transient notification's state: a message plus a
// tick-based lifetime (`ttl` advances, driven from App.on_tick like
// SpinnerState). The last quarter of its life fades out by easing
// the text color toward the toast background.
pub struct ToastState {
pub mut:
	message string
	ttl     int = 40
	age     int
}

// new_toast creates a visible toast with the default lifetime.
pub fn new_toast(message string) ToastState {
	return ToastState{
		message: message
	}
}

// show displays `message`, restarting its lifetime.
pub fn (mut s ToastState) show(message string) {
	s.message = message
	s.age = 0
}

// visible reports whether the toast is currently on screen.
pub fn (s &ToastState) visible() bool {
	return s.message.len > 0 && s.ttl > 0 && s.age < s.ttl
}

// advance ages the toast by one tick; it reports whether the toast
// is still visible afterwards.
pub fn (mut s ToastState) advance() bool {
	if s.visible() {
		s.age++
	}
	return s.visible()
}

// toast_node builds the toast row (accent background, fading text
// near end of life) or an empty node when not visible. Id 'toast'.
pub fn toast_node(state &ToastState, width int) Node {
	return toast_node_t(state, width, default_theme())
}

// toast_node_t is toast_node with an explicit theme.
pub fn toast_node_t(state &ToastState, width int, theme Theme) Node {
	if !state.visible() || width <= 0 {
		mut empty := text_node('')
		empty.id = 'toast'
		return empty
	}
	mut fg := theme.accent_fg
	p := f64(state.age) / f64(state.ttl)
	if p > 0.75 {
		fg = lerp_color(theme.accent_fg, theme.accent, ease_out_cubic((p - 0.75) / 0.25))
	}
	text := truncate_graphemes('▎ ${state.message}', width)
	mut n := span_node([
		Span{
			text:   pad_to_width(text, width)
			fg:     fg
			bg:     theme.accent
			has_fg: true
			has_bg: true
			bold:   true
		},
	])
	n.id = 'toast'
	return n
}

fn dialog_box(title string, body string, hint string, width int, theme Theme, id string) Node {
	w := if width < 8 { 8 } else { width }
	inner := w - 2
	content_cols := inner - 2
	border_col := theme.border
	border_span := fn [border_col] (text string) Span {
		return Span{
			text:   text
			fg:     border_col
			has_fg: true
		}
	}
	mut rows := []Node{}
	title_text := truncate_graphemes(title, content_cols)
	top_left := '╭─ '
	top_right_space := w - str_width(top_left) - str_width(title_text) - 1
	right_dashes := if top_right_space < 0 { '' } else { '─'.repeat(top_right_space) }
	rows << span_node([
		border_span(top_left),
		Span{
			text:   title_text
			fg:     theme.accent
			has_fg: true
			bold:   true
		},
		border_span(right_dashes + '╮'),
	])
	for line in body.split('\n') {
		rows << span_node([
			border_span('│ '),
			Span{
				text:   pad_to_width(truncate_graphemes(line, content_cols), content_cols)
				fg:     theme.fg
				has_fg: true
			},
			border_span(' │'),
		])
	}
	if hint.len > 0 {
		rows << span_node([
			border_span('│ '),
			Span{
				text:   pad_to_width(truncate_graphemes(hint, content_cols), content_cols)
				fg:     theme.dim_fg
				has_fg: true
				italic: true
			},
			border_span(' │'),
		])
	}
	rows << span_node([border_span('╰' + '─'.repeat(inner) + '╯')])
	mut n := container_node(Layout{ direction: .column }, rows)
	n.focusable = true
	n.id = id
	return n
}

// dialog_node builds a bordered dialog box: accent title on the top
// border, body lines, and a bottom border, all themed. The box is
// focusable with id 'dialog'.
pub fn dialog_node(title string, body string, width int) Node {
	return dialog_node_t(title, body, width, default_theme())
}

// dialog_node_t is dialog_node with an explicit theme.
pub fn dialog_node_t(title string, body string, width int, theme Theme) Node {
	return dialog_box(title, body, '', width, theme, 'dialog')
}

// ModalState is a modal dialog's open/reveal state. show() opens it
// at reveal 0; advance() (from App.on_tick) eases it open; hide()
// closes it immediately. While open, the modal node is focusable
// with id 'modal'.
pub struct ModalState {
pub mut:
	open     bool
	progress f64
}

// new_modal creates a closed ModalState.
pub fn new_modal() ModalState {
	return ModalState{}
}

// show opens the modal, restarting the reveal animation.
pub fn (mut s ModalState) show() {
	s.open = true
	s.progress = 0
}

// hide closes the modal immediately.
pub fn (mut s ModalState) hide() {
	s.open = false
	s.progress = 0
}

// is_open reports whether the modal is currently shown.
pub fn (s &ModalState) is_open() bool {
	return s.open
}

// advance moves the opening reveal forward by one frame step (1/12)
// and returns the new raw progress.
pub fn (mut s ModalState) advance() f64 {
	if s.open {
		s.progress += 1.0 / 12.0
		if s.progress > 1 {
			s.progress = 1
		}
	}
	return s.progress
}

// modal_node builds the modal dialog (same box as dialog_node plus
// an '[Enter] OK   [Esc] Cancel' hint row) revealed according to the
// state's eased progress. Closed modals render an empty node.
pub fn modal_node(state &ModalState, title string, body string, width int) Node {
	return modal_node_t(state, title, body, width, default_theme())
}

// modal_node_t is modal_node with an explicit theme.
pub fn modal_node_t(state &ModalState, title string, body string, width int, theme Theme) Node {
	if !state.is_open() {
		mut empty := text_node('')
		empty.id = 'modal'
		return empty
	}
	full := dialog_box(title, body, '[Enter] OK   [Esc] Cancel', width, theme, 'modal')
	eased := ease_out_cubic(state.progress)
	mut visible_rows := int(eased * f64(full.children.len) + 0.999)
	if visible_rows < 1 {
		visible_rows = 1
	}
	if visible_rows >= full.children.len {
		return full
	}
	mut n := container_node(Layout{ direction: .column }, full.children[..visible_rows])
	n.focusable = true
	n.id = 'modal'
	return n
}

// Canvas is a braille dot canvas of width×height cells (each cell
// holds a 2×4 dot sub-grid). Coordinates are dot coordinates:
// x in 0..width*2-1 left-to-right, y in 0..height*4-1 top-to-bottom.
// Out-of-bounds drawing is ignored. Build custom plots (curves,
// shapes, sparklines) with set_pixel/line/rect, then render with
// canvas_node.
pub struct Canvas {
pub mut:
	width  int
	height int
	bits   []u32
}

// new_canvas creates a blank canvas; negative sizes clamp to 0.
pub fn new_canvas(width int, height int) Canvas {
	w := if width < 0 { 0 } else { width }
	h := if height < 0 { 0 } else { height }
	mut bits := []u32{}
	for _ in 0 .. w * h {
		bits << 0
	}
	return Canvas{
		width:  w
		height: h
		bits:   bits
	}
}

// set_pixel sets the dot at (x, y); out of bounds is a no-op.
pub fn (mut c Canvas) set_pixel(x int, y int) {
	if c.width <= 0 || c.height <= 0 {
		return
	}
	if x < 0 || x >= c.width * 2 || y < 0 || y >= c.height * 4 {
		return
	}
	c.bits[(y / 4) * c.width + (x / 2)] |= braille_plot_bit(x % 2, y % 4)
}

// clear resets every dot.
pub fn (mut c Canvas) clear() {
	for i in 0 .. c.bits.len {
		c.bits[i] = 0
	}
}

// line draws an interpolated line of dots from (x0, y0) to (x1, y1)
// inclusive.
pub fn (mut c Canvas) line(x0 int, y0 int, x1 int, y1 int) {
	mut dx := x1 - x0
	if dx < 0 {
		dx = -dx
	}
	mut dy := y1 - y0
	if dy < 0 {
		dy = -dy
	}
	steps := if dx > dy { dx } else { dy }
	if steps == 0 {
		c.set_pixel(x0, y0)
		return
	}
	for s in 0 .. steps + 1 {
		px := int(f64(x0) + f64(x1 - x0) * f64(s) / f64(steps) + 0.5)
		py := int(f64(y0) + f64(y1 - y0) * f64(s) / f64(steps) + 0.5)
		c.set_pixel(px, py)
	}
}

// rect draws an outline rectangle with corners at (x, y) and
// (x+w-1, y+h-1) in dot coordinates.
pub fn (mut c Canvas) rect(x int, y int, w int, h int) {
	if w <= 0 || h <= 0 {
		return
	}
	c.line(x, y, x + w - 1, y)
	c.line(x + w - 1, y, x + w - 1, y + h - 1)
	c.line(x + w - 1, y + h - 1, x, y + h - 1)
	c.line(x, y + h - 1, x, y)
}

// canvas_node renders the canvas as accent-bold braille rows. Id
// 'canvas'.
pub fn canvas_node(c &Canvas) Node {
	return canvas_node_t(c, default_theme())
}

// canvas_node_t is canvas_node with an explicit theme.
pub fn canvas_node_t(c &Canvas, theme Theme) Node {
	mut nodes := []Node{}
	for cy in 0 .. c.height {
		mut row := []rune{}
		for cx in 0 .. c.width {
			b := c.bits[cy * c.width + cx]
			if b == 0 {
				row << ` `
			} else {
				row << rune(0x2800 + int(b))
			}
		}
		nodes << span_node([
			Span{
				text:   row.string()
				fg:     theme.accent
				has_fg: true
				bold:   true
			},
		])
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.id = 'canvas'
	return n
}

// SelectState is a dropdown select's state: the chosen index plus
// whether the option list is expanded and which row is highlighted
// while open. Keyboard: Enter/Space opens (closed) or confirms
// (open), Esc closes without choosing, Up/k and Down/j move the
// highlight (open, clamped) or cycle the selection (closed, wraps).
pub struct SelectState {
pub mut:
	options   []string
	selected  int
	expanded  bool
	highlight int
}

// new_select creates a SelectState; selected is clamped and the
// highlight starts there, collapsed.
pub fn new_select(options []string, selected int) SelectState {
	mut sel := selected
	if sel < 0 || options.len == 0 {
		sel = 0
	}
	if options.len > 0 && sel > options.len - 1 {
		sel = options.len - 1
	}
	return SelectState{
		options:   options
		selected:  sel
		highlight: sel
	}
}

// open expands the dropdown with the highlight on the selection.
pub fn (mut s SelectState) open() {
	s.expanded = true
	s.highlight = s.selected
}

// close collapses the dropdown without changing the selection.
pub fn (mut s SelectState) close() {
	s.expanded = false
}

// toggle expands when collapsed (highlight on selection) and
// collapses without choosing when expanded.
pub fn (mut s SelectState) toggle() {
	if s.expanded {
		s.close()
	} else {
		s.open()
	}
}

// set_selected clamps and sets the selection (and highlight) to i;
// it returns true when the selection changed.
pub fn (mut s SelectState) set_selected(i int) bool {
	mut v := i
	if v < 0 {
		v = 0
	}
	if s.options.len > 0 && v > s.options.len - 1 {
		v = s.options.len - 1
	}
	changed := v != s.selected
	s.selected = v
	s.highlight = v
	return changed
}

// handle_key drives the dropdown: Enter/Space opens or confirms,
// Esc closes (open only), Up/Down moves the highlight (open,
// clamped) or cycles the selection (closed, wraps). It returns
// true when the key was handled.
pub fn (mut s SelectState) handle_key(code tui.KeyCode) bool {
	if s.options.len == 0 {
		return false
	}
	if !s.expanded {
		if code == .enter || code == .space {
			s.open()
			return true
		}
		if code == .up || code == .k {
			return s.set_selected(s.selected - 1 + s.options.len)
		}
		if code == .down || code == .j {
			return s.set_selected((s.selected + 1) % s.options.len)
		}
		return false
	}
	if code == .escape {
		s.close()
		return true
	}
	if code == .enter || code == .space {
		s.selected = s.highlight
		s.close()
		return true
	}
	if code == .up || code == .k {
		if s.highlight > 0 {
			s.highlight--
			return true
		}
		return false
	}
	if code == .down || code == .j {
		if s.highlight < s.options.len - 1 {
			s.highlight++
			return true
		}
		return false
	}
	return false
}

// select_node builds the dropdown: a header row with the selected
// option and ▾/▴, plus the option rows while expanded (highlight in
// accent, the chosen one marked). The container is focusable with
// id 'select'.
pub fn select_node(state &SelectState) Node {
	return select_node_t(state, default_theme())
}

// select_node_t is select_node with an explicit theme.
pub fn select_node_t(state &SelectState, theme Theme) Node {
	label := if state.options.len > 0 { state.options[state.selected] } else { '' }
	arrow := if state.expanded { '▴' } else { '▾' }
	mut header := text_node('${label} ${arrow}')
	header.fg = theme.fg
	header.bold = true
	mut nodes := [header]
	if state.expanded {
		for i, opt in state.options {
			mut row := text_node('  ${opt}')
			if i == state.highlight {
				row.bg = theme.accent
				row.fg = theme.accent_fg
				row.paint_bg = true
				row.bold = true
				if i == state.selected {
					row.text = '▸ ${opt}'
				} else {
					row.text = '▸ ${opt}'
				}
			} else if i == state.selected {
				row.text = '✓ ${opt}'
				row.fg = theme.accent
				row.bold = true
			} else {
				row.fg = theme.dim_fg
			}
			nodes << row
		}
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.focusable = true
	n.id = 'select'
	return n
}

// CommandPaletteState is a command palette's state: the command
// list, a filter query edited through an embedded InputState, the
// highlighted row within the filtered list, and open/closed.
// Keyboard (via handle_key): printable/backspace edits the query,
// Up/Down (arrows only, so j/k still type) moves the highlight,
// Enter closes keeping the highlight readable via selected(), Esc
// closes without choosing.
pub struct CommandPaletteState {
pub mut:
	commands  []string
	input     InputState
	highlight int
	open      bool
}

// new_command_palette creates a closed CommandPaletteState.
pub fn new_command_palette(commands []string) CommandPaletteState {
	return CommandPaletteState{
		commands: commands
	}
}

// open shows the palette with an empty query and highlight at 0.
pub fn (mut s CommandPaletteState) open() {
	s.open = true
	s.input = InputState{}
	s.highlight = 0
}

// close hides the palette; the highlight is kept for selected().
pub fn (mut s CommandPaletteState) close() {
	s.open = false
}

// is_open reports whether the palette is currently shown.
pub fn (s &CommandPaletteState) is_open() bool {
	return s.open
}

// filtered returns the commands whose text contains the query
// (case-insensitive substring; empty query matches all).
pub fn (s &CommandPaletteState) filtered() []string {
	q := s.input.text.to_lower()
	if q.len == 0 {
		return s.commands
	}
	mut out := []string{}
	for c in s.commands {
		if c.to_lower().contains(q) {
			out << c
		}
	}
	return out
}

// selected returns the highlighted filtered command, or none when
// the filtered list is empty.
pub fn (s &CommandPaletteState) selected() ?string {
	f := s.filtered()
	if f.len == 0 {
		return none
	}
	mut h := s.highlight
	if h < 0 {
		h = 0
	}
	if h > f.len - 1 {
		h = f.len - 1
	}
	return f[h]
}

// handle_key drives the palette while open (see the type doc). It
// returns true when the key was handled (including Enter/Esc
// closing, after which selected() still reports the choice).
pub fn (mut s CommandPaletteState) handle_key(code tui.KeyCode, input string, ctrl bool, alt bool) bool {
	if !s.open {
		return false
	}
	if code == .escape {
		s.close()
		return true
	}
	if code == .enter {
		s.close()
		return true
	}
	if code == .up {
		if s.highlight > 0 {
			s.highlight--
			return true
		}
		return false
	}
	if code == .down {
		if s.highlight < s.filtered().len - 1 {
			s.highlight++
			return true
		}
		return false
	}
	changed := s.input.handle_key_ex(code, input, ctrl, alt)
	if changed {
		f := s.filtered()
		if f.len == 0 {
			s.highlight = 0
		} else if s.highlight > f.len - 1 {
			s.highlight = f.len - 1
		}
	}
	return changed
}

// command_palette_node builds the palette panel: a query row with a
// block cursor, then the filtered commands (highlighted row in
// accent). Closed palettes render an empty node. Id 'palette'.
pub fn command_palette_node(state &CommandPaletteState) Node {
	return command_palette_node_t(state, default_theme())
}

// command_palette_node_t is command_palette_node with a theme.
pub fn command_palette_node_t(state &CommandPaletteState, theme Theme) Node {
	if !state.is_open() {
		mut empty := text_node('')
		empty.id = 'palette'
		return empty
	}
	mut query_row := text_node('❯ ${state.input.text}▌')
	query_row.fg = theme.fg
	query_row.bold = true
	mut nodes := [query_row]
	f := state.filtered()
	if f.len == 0 {
		mut none_row := text_node('  (no matches)')
		none_row.fg = theme.dim_fg
		none_row.italic = true
		nodes << none_row
	}
	for i, cmd in f {
		mut row := text_node('  ${cmd}')
		if i == state.highlight {
			row.text = '▸ ${cmd}'
			row.bg = theme.accent
			row.fg = theme.accent_fg
			row.paint_bg = true
			row.bold = true
		} else {
			row.fg = theme.dim_fg
		}
		nodes << row
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.focusable = true
	n.id = 'palette'
	return n
}

// bar_chart_node builds a vertical bar chart of `data` rescaled to
// `width` bars × `height` rows using full blocks, colored with the
// default theme accent. Empty data renders blank rows. Id 'barchart'.
pub fn bar_chart_node(data []f64, width int, height int) Node {
	return bar_chart_node_t(data, width, height, default_theme())
}

// bar_chart_node_t is bar_chart_node with an explicit theme.
pub fn bar_chart_node_t(data []f64, width int, height int, theme Theme) Node {
	if width <= 0 || height <= 0 {
		mut empty := text_node('')
		empty.id = 'barchart'
		return empty
	}
	mut levels := []int{}
	for _ in 0 .. width {
		levels << 0
	}
	if data.len > 0 {
		mut minv := data[0]
		mut maxv := data[0]
		for v in data {
			if v != v {
				continue
			}
			if v < minv {
				minv = v
			}
			if v > maxv {
				maxv = v
			}
		}
		for i in 0 .. width {
			mut idx := int((f64(i) + 0.5) * f64(data.len) / f64(width))
			if idx > data.len - 1 {
				idx = data.len - 1
			}
			v := data[idx]
			mut lvl := 0
			if maxv > minv && v == v {
				lvl = int((v - minv) / (maxv - minv) * f64(height - 1) + 0.5)
				if lvl > height - 1 {
					lvl = height - 1
				}
			} else if maxv == minv {
				lvl = height - 1
			}
			levels[i] = lvl
		}
	}
	mut nodes := []Node{}
	for lvl := height - 1; lvl >= 0; lvl-- {
		mut row := []rune{}
		for i in 0 .. width {
			if levels[i] >= lvl {
				row << `█`
			} else {
				row << ` `
			}
		}
		nodes << span_node([
			Span{
				text:   row.string()
				fg:     theme.accent
				has_fg: true
				bold:   true
			},
		])
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.id = 'barchart'
	return n
}

// TableState is an interactive table's state: headers, rows, and
// the selected row index. Keyboard: Up/k and Down/j move (clamped),
// Home/End jump to the first/last row.
pub struct TableState {
pub mut:
	headers  []string
	rows     [][]string
	selected int
}

// new_table creates a TableState; selected starts at 0.
pub fn new_table(headers []string, rows [][]string) TableState {
	return TableState{
		headers: headers
		rows:    rows
	}
}

// set_selected clamps and sets the selected row; true when changed.
pub fn (mut s TableState) set_selected(i int) bool {
	mut v := i
	if v < 0 {
		v = 0
	}
	if s.rows.len > 0 && v > s.rows.len - 1 {
		v = s.rows.len - 1
	}
	changed := v != s.selected
	s.selected = v
	return changed
}

// handle_key moves the selection with Up/k, Down/j, Home, and End
// (clamped). It returns true when the selection changed.
pub fn (mut s TableState) handle_key(code tui.KeyCode) bool {
	if code == .up || code == .k {
		return s.set_selected(s.selected - 1)
	}
	if code == .down || code == .j {
		return s.set_selected(s.selected + 1)
	}
	if code == .home {
		return s.set_selected(0)
	}
	if code == .end {
		return s.set_selected(s.rows.len - 1)
	}
	return false
}

// visible_range returns the [start, end) row window of the given
// body height that shows the selection.
pub fn (s &TableState) visible_range(height int) (int, int) {
	return list_window_range(s.rows.len, s.selected, height)
}

// table_state_node builds the interactive table: accent-bold
// header, dim separator, and `height` body rows around the
// selection (selected row in accent). Column widths are the widest
// cell per column. The container is focusable with id 'table'.
pub fn table_state_node(state &TableState, height int) Node {
	return table_state_node_t(state, height, default_theme())
}

// table_state_node_t is table_state_node with an explicit theme.
pub fn table_state_node_t(state &TableState, height int, theme Theme) Node {
	ncols := state.headers.len
	mut widths := []int{len: ncols}
	for i in 0 .. ncols {
		mut mw := str_width(state.headers[i])
		for row in state.rows {
			if i < row.len {
				rw := str_width(row[i])
				if rw > mw {
					mw = rw
				}
			}
		}
		widths[i] = mw
	}
	mut total_w := 0
	for w in widths {
		total_w += w
	}
	if ncols > 1 {
		total_w += ncols - 1
	}
	span_row := fn [theme] (cells []string, widths []int, selected bool) Node {
		mut spans := []Span{}
		for i, cell_text in cells {
			txt := pad_to_width(truncate_cols(cell_text, widths[i]), widths[i])
			if i > 0 {
				spans << Span{
					text:   ' '
					fg:     theme.dim_fg
					has_fg: true
				}
			}
			if selected {
				spans << Span{
					text:   txt
					fg:     theme.accent_fg
					bg:     theme.accent
					has_fg: true
					has_bg: true
					bold:   true
				}
			} else {
				spans << Span{
					text:   txt
					fg:     theme.fg
					has_fg: true
				}
			}
		}
		return span_node(spans)
	}
	mut nodes := []Node{}
	mut header_spans := []Span{}
	for i, htxt in state.headers {
		if i > 0 {
			header_spans << Span{
				text:   ' '
				fg:     theme.dim_fg
				has_fg: true
			}
		}
		header_spans << Span{
			text:   pad_to_width(truncate_cols(htxt, widths[i]), widths[i])
			fg:     theme.accent
			has_fg: true
			bold:   true
		}
	}
	nodes << span_node(header_spans)
	nodes << span_node([
		Span{
			text:   '─'.repeat(total_w)
			fg:     theme.border
			has_fg: true
		},
	])
	start, end := state.visible_range(height)
	for ri in start .. end {
		row := state.rows[ri]
		mut cells := []string{}
		for ci in 0 .. ncols {
			cells << if ci < row.len { row[ci] } else { '' }
		}
		nodes << span_row(cells, widths, ri == state.selected)
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.focusable = true
	n.id = 'table'
	return n
}

// help_node builds a one-row keymap legend: each binding dimmed and
// italic, joined by '  ·  '. Id 'help'.
pub fn help_node(bindings []string) Node {
	return help_node_t(bindings, default_theme())
}

// help_node_t is help_node with an explicit theme.
pub fn help_node_t(bindings []string, theme Theme) Node {
	mut spans := []Span{}
	for i, b in bindings {
		if i > 0 {
			spans << Span{
				text:   '  ·  '
				fg:     theme.border
				has_fg: true
			}
		}
		spans << Span{
			text:   b
			fg:     theme.dim_fg
			has_fg: true
			italic: true
		}
	}
	mut n := span_node(spans)
	n.id = 'help'
	return n
}

// LogViewerState is a scrolling log viewer's state: appended lines
// plus a scroll offset counted back from the tail (0 = following
// the newest lines). Keyboard: Up/Down scroll by one, PageUp/
// PageDown by ten, Home jumps to the top, End re-enters follow mode.
pub struct LogViewerState {
pub mut:
	lines  []string
	offset int
	follow bool = true
}

// new_log_viewer creates an empty LogViewerState in follow mode.
pub fn new_log_viewer() LogViewerState {
	return LogViewerState{}
}

// append adds one log line; in follow mode the view stays pinned to
// the newest lines.
pub fn (mut s LogViewerState) append(line string) {
	s.lines << line
}

// visible_range returns the [start, end) line window for `height`
// rows: bottom-pinned when following (offset 0), otherwise scrolled
// back by `offset` lines from the tail, clamped to the content.
pub fn (s &LogViewerState) visible_range(height int) (int, int) {
	if height <= 0 || s.lines.len == 0 {
		return 0, 0
	}
	mut max_start := s.lines.len - height
	if max_start < 0 {
		max_start = 0
	}
	mut start := s.lines.len - height - s.offset
	if start < 0 {
		start = 0
	}
	if start > max_start {
		start = max_start
	}
	end := start + height
	if end > s.lines.len {
		return start, s.lines.len
	}
	return start, end
}

// handle_key scrolls with Up/Down (by one), PageUp/PageDown (by
// ten), Home (top), and End (follow tail). It returns true when
// the view changed.
pub fn (mut s LogViewerState) handle_key(code tui.KeyCode) bool {
	old_offset := s.offset
	match code {
		.up, .k {
			s.offset++
		}
		.down, .j {
			s.offset--
		}
		.page_up {
			s.offset += 10
		}
		.page_down {
			s.offset -= 10
		}
		.home {
			s.offset = s.lines.len
		}
		.end {
			s.offset = 0
		}
		else {
			return false
		}
	}
	if s.offset < 0 {
		s.offset = 0
	}
	s.follow = s.offset == 0
	return s.offset != old_offset
}

// log_viewer_node builds the visible window of log lines truncated
// to `width` columns. The container is focusable with id
// 'logviewer'.
pub fn log_viewer_node(state &LogViewerState, width int, height int) Node {
	return log_viewer_node_t(state, width, height, default_theme())
}

// log_viewer_node_t is log_viewer_node with an explicit theme.
pub fn log_viewer_node_t(state &LogViewerState, width int, height int, theme Theme) Node {
	start, end := state.visible_range(height)
	mut nodes := []Node{}
	for i in start .. end {
		mut row := text_node(truncate_graphemes(state.lines[i], width))
		row.fg = theme.fg
		nodes << row
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.focusable = true
	n.id = 'logviewer'
	return n
}

// ChartSeries is one plotted series in chart_multi_node: values
// drawn either as braille line segments (dots=false, the default
// chart style) or as ● points at each value (dots=true). fg/has_fg
// override the theme color for this series.
pub struct ChartSeries {
pub mut:
	label  string
	values []f64
	fg     tui.Color
	has_fg bool
	dots   bool
}

fn series_color(s ChartSeries, idx int, theme Theme) tui.Color {
	if s.has_fg {
		return s.fg
	}
	if idx == 0 {
		return theme.accent
	}
	return theme.dim_fg
}

// chart_multi_node plots several series over one shared value
// range: braille series as lines, dots series as ● points on top.
// The first row is a legend ('● label' for dots series, '· label'
// for braille series). Id 'chart'.
pub fn chart_multi_node(series []ChartSeries, width int, height int) Node {
	return chart_multi_node_t(series, width, height, default_theme())
}

// chart_multi_node_t is chart_multi_node with an explicit theme.
pub fn chart_multi_node_t(series []ChartSeries, width int, height int, theme Theme) Node {
	if width <= 0 || height <= 0 || series.len == 0 {
		mut empty := text_node('')
		empty.id = 'chart'
		return empty
	}
	cols := width * 2
	drows := height * 4
	mut minv := 0.0
	mut maxv := 0.0
	mut have_valid := false
	for s in series {
		for v in s.values {
			if v != v {
				continue
			}
			if !have_valid {
				minv = v
				maxv = v
				have_valid = true
			} else {
				if v < minv {
					minv = v
				}
				if v > maxv {
					maxv = v
				}
			}
		}
	}
	map_x := fn [cols] (i int, total int) int {
		if total <= 1 {
			return 0
		}
		return int(f64(i) * f64(cols - 1) / f64(total - 1) + 0.5)
	}
	map_y := fn [drows, minv, maxv] (v f64) int {
		mut yb := drows / 2
		if maxv > minv {
			yb = int((v - minv) / (maxv - minv) * f64(drows - 1) + 0.5)
		}
		return (drows - 1) - yb
	}
	mut bits := []u32{}
	mut owners := []int{}
	for _ in 0 .. width * height {
		bits << 0
		owners << -1
	}
	// Braille series first; the first series to touch a cell owns it.
	for si, s in series {
		if s.dots {
			continue
		}
		mut prevx := 0
		mut prevy := 0
		mut have_prev := false
		for i, v in s.values {
			if v != v {
				have_prev = false
				continue
			}
			x := map_x(i, s.values.len)
			y := map_y(v)
			if have_prev {
				mut adx := x - prevx
				if adx < 0 {
					adx = -adx
				}
				mut ady := y - prevy
				if ady < 0 {
					ady = -ady
				}
				steps := if adx > ady { adx } else { ady }
				if steps == 0 {
					cell := (y / 4) * width + (x / 2)
					bits[cell] |= braille_plot_bit(x % 2, y % 4)
					if owners[cell] < 0 {
						owners[cell] = si
					}
				} else {
					for step in 0 .. steps + 1 {
						px := int(f64(prevx) + f64(x - prevx) * f64(step) / f64(steps) + 0.5)
						py := int(f64(prevy) + f64(y - prevy) * f64(step) / f64(steps) + 0.5)
						if px >= 0 && px < cols && py >= 0 && py < drows {
							cell := (py / 4) * width + (px / 2)
							bits[cell] |= braille_plot_bit(px % 2, py % 4)
							if owners[cell] < 0 {
								owners[cell] = si
							}
						}
					}
				}
			} else {
				cell := (y / 4) * width + (x / 2)
				bits[cell] |= braille_plot_bit(x % 2, y % 4)
				if owners[cell] < 0 {
					owners[cell] = si
				}
			}
			prevx = x
			prevy = y
			have_prev = true
		}
	}
	// Dots series on top, overwriting cell ownership.
	for si, s in series {
		if !s.dots {
			continue
		}
		for i, v in s.values {
			if v != v {
				continue
			}
			x := map_x(i, s.values.len)
			y := map_y(v)
			owners[(y / 4) * width + (x / 2)] = si
		}
	}
	mut nodes := []Node{}
	// Legend row.
	mut legend_spans := []Span{}
	for si, s in series {
		if si > 0 {
			legend_spans << Span{
				text:   '  '
				fg:     theme.dim_fg
				has_fg: true
			}
		}
		glyph := if s.dots { '● ' } else { '· ' }
		legend_spans << Span{
			text:   glyph + s.label
			fg:     series_color(s, si, theme)
			has_fg: true
			bold:   true
		}
	}
	nodes << span_node(legend_spans)
	// Plot rows as run-length spans by owning series.
	for cy in 0 .. height {
		mut spans := []Span{}
		mut cur_owner := -2
		mut cur_text := []rune{}
		for cx in 0 .. width {
			cell := cy * width + cx
			owner := owners[cell]
			mut ch := ` `
			if owner >= 0 && series[owner].dots {
				ch = `●`
			} else if bits[cell] > 0 {
				ch = rune(0x2800 + int(bits[cell]))
			}
			if owner != cur_owner {
				if cur_text.len > 0 {
					spans << Span{
						text:   cur_text.string()
						fg:     if cur_owner >= 0 {
							series_color(series[cur_owner], cur_owner, theme)
						} else {
							theme.fg
						}
						has_fg: cur_owner >= 0
						bold:   cur_owner >= 0
					}
				}
				cur_owner = owner
				cur_text = []rune{}
			}
			cur_text << ch
		}
		if cur_text.len > 0 {
			spans << Span{
				text:   cur_text.string()
				fg:     if cur_owner >= 0 {
					series_color(series[cur_owner], cur_owner, theme)
				} else {
					theme.fg
				}
				has_fg: cur_owner >= 0
				bold:   cur_owner >= 0
			}
		}
		nodes << span_node(spans)
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.id = 'chart'
	return n
}

// donut_node builds a braille ring gauge: the ring is drawn
// clockwise from the top, filled (accent) up to `ratio` (clamped
// 0..1) and dim for the remainder. Width×height are in cells.
// Id 'donut'.
pub fn donut_node(ratio f64, width int, height int) Node {
	return donut_node_t(ratio, width, height, default_theme())
}

// donut_node_t is donut_node with an explicit theme.
pub fn donut_node_t(ratio f64, width int, height int, theme Theme) Node {
	if width <= 0 || height <= 0 {
		mut empty := text_node('')
		empty.id = 'donut'
		return empty
	}
	mut r := ratio
	if r != r || r < 0 {
		r = 0
	}
	if r > 1 {
		r = 1
	}
	cols := width * 2
	drows := height * 4
	cx := f64(cols - 1) / 2.0
	cy := f64(drows - 1) / 2.0
	rx := f64(cols) / 2.0 - 0.5
	ry := f64(drows) / 2.0 - 0.5
	two_pi := 6.283185307179586
	mut nodes := []Node{}
	for cell_y in 0 .. height {
		mut spans := []Span{}
		mut cur_filled := false
		mut cur_started := false
		mut cur_text := []rune{}
		for cell_x in 0 .. width {
			// Gather the cell's 2×4 dots into one braille rune plus
			// a filled/empty classification by majority of ring dots.
			mut bits := u32(0)
			mut filled_dots := 0
			mut ring_dots := 0
			for dy in 0 .. 4 {
				for dx in 0 .. 2 {
					x := cell_x * 2 + dx
					y := cell_y * 4 + dy
					nx := (f64(x) - cx) / rx
					ny := (f64(y) - cy) / ry
					rad := math.sqrt(nx * nx + ny * ny)
					if rad >= 0.62 && rad <= 1.0 {
						ring_dots++
						mut ang := math.atan2(nx, -ny)
						if ang < 0 {
							ang += two_pi
						}
						if ang <= r * two_pi {
							filled_dots++
						}
						bits |= braille_plot_bit(dx, dy)
					}
				}
			}
			is_filled := ring_dots > 0 && filled_dots * 2 >= ring_dots
			group_filled := is_filled
			if !cur_started || group_filled != cur_filled {
				if cur_text.len > 0 {
					spans << Span{
						text:   cur_text.string()
						fg:     if cur_filled { theme.accent } else { theme.border }
						has_fg: true
						bold:   cur_filled
					}
				}
				cur_started = true
				cur_filled = group_filled
				cur_text = []rune{}
			}
			if bits == 0 {
				cur_text << ` `
			} else {
				cur_text << rune(0x2800 + int(bits))
			}
		}
		if cur_text.len > 0 {
			spans << Span{
				text:   cur_text.string()
				fg:     if cur_filled { theme.accent } else { theme.border }
				has_fg: true
				bold:   cur_filled
			}
		}
		nodes << span_node(spans)
	}
	mut n := container_node(Layout{ direction: .column }, nodes)
	n.id = 'donut'
	return n
}
