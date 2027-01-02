// Generates docs/api.md from the doc comments in vtui/*.v.
// Run from the repo root: v run docs/generate_docs.v
// (on proot machines add -cc clang -d use_bundled_libgc)
// CI fails when the committed docs/api.md differs from the generated
// output, so the summary can never drift from the source.
//
// Every public declaration must be classified below as Stable or
// Low-level (exact signature title as key). An unclassified or stale
// entry makes the generator exit non-zero and name the offender, so
// new API cannot slip in without a conscious tier decision — and a
// signature change forces re-classification review.
import os

struct Entry {
	title     string
	signature string
	comment   string
}

struct FileDocs {
	file    string
	entries []Entry
}

fn strip_suffix(s string, suf string) string {
	if s.ends_with(suf) {
		return s[..s.len - suf.len]
	}
	return s
}

// stable_titles is the public surface promised to stay compatible:
// App + callback types, widgets and widget state, Theme, Node/Layout
// scene construction, hit-test/focus queries, text-width utilities,
// and the reactive primitives.
fn stable_titles() map[string]bool {
	return {
		'pub type SceneFn = fn () Node':                                                                                                          true
		'pub type KeyFn = fn (&tui.Event) bool':                                                                                                  true
		'pub type MouseFn = fn (&tui.Event) bool':                                                                                                true
		'pub type ResizeFn = fn (int, int)':                                                                                                      true
		'pub type TickFn = fn (i64, i64) bool':                                                                                                   true
		'pub fn ease_linear(t f64) f64':                                                                                                          true
		'pub fn ease_in_cubic(t f64) f64':                                                                                                        true
		'pub fn ease_out_cubic(t f64) f64':                                                                                                       true
		'pub fn ease_in_out_cubic(t f64) f64':                                                                                                    true
		'pub type DirtyFn = fn () bool':                                                                                                          true
		'pub struct App':                                                                                                                         true
		'pub fn new_app(scene SceneFn) &App':                                                                                                     true
		'pub fn (mut a App) mark_dirty()':                                                                                                        true
		'pub fn (mut a App) check_dirty() bool':                                                                                                  true
		'pub fn (mut a App) run() !':                                                                                                             true
		'pub fn rune_width(r rune) int':                                                                                                          true
		'pub fn split_graphemes(s string) []string':                                                                                              true
		'pub fn grapheme_width(g string) int':                                                                                                    true
		'pub fn code_block_node(code string, line_numbers bool) Node':                                                                            true
		'pub fn markdown_node(md string, width int) Node':                                                                                        true
		'pub enum Direction':                                                                                                                     true
		'pub enum Justify':                                                                                                                       true
		'pub enum Align':                                                                                                                         true
		'pub const sizing_min_content = -2':                                                                                                      true
		'pub struct Span':                                                                                                                        true
		'pub struct Layout':                                                                                                                      true
		'pub struct Node':                                                                                                                        true
		'pub fn leaf_node(width int, height int) Node':                                                                                           true
		'pub fn text_node(text string) Node':                                                                                                     true
		'pub fn container_node(layout Layout, children []Node) Node':                                                                             true
		'pub fn (l &Layout) pad_top() int':                                                                                                       true
		'pub fn (l &Layout) pad_right() int':                                                                                                     true
		'pub fn (l &Layout) pad_bottom() int':                                                                                                    true
		'pub fn (l &Layout) pad_left() int':                                                                                                      true
		'pub fn (l &Layout) mar_top() int':                                                                                                       true
		'pub fn (l &Layout) mar_right() int':                                                                                                     true
		'pub fn (l &Layout) mar_bottom() int':                                                                                                    true
		'pub fn (l &Layout) mar_left() int':                                                                                                      true
		'pub fn focusable_nodes(root &Node) []&Node':                                                                                             true
		'pub fn find_by_id(root &Node, id string) ?&Node':                                                                                        true
		'pub fn hit_id(root &Node, x int, y int) string':                                                                                         true
		'pub fn hit_test(node &Node, x int, y int) ?&Node':                                                                                       true
		'pub struct Signal[T]':                                                                                                                   true
		'pub fn signal[T](initial T) Signal[T]':                                                                                                  true
		'pub fn (mut s Signal[T]) get() T':                                                                                                       true
		'pub fn (mut s Signal[T]) set(new_value T) bool':                                                                                         true
		'pub fn (mut s Signal[T]) update(f fn (T) T) T':                                                                                          true
		'pub fn (mut s Signal[T]) version() u64':                                                                                                 true
		'pub struct Tracker':                                                                                                                     true
		'pub fn new_tracker() Tracker':                                                                                                           true
		'pub fn watch[T](mut t Tracker, name string, s &Signal[T]) bool':                                                                         true
		'pub fn (mut t Tracker) invalidate_all()':                                                                                                true
		'pub struct Task[T]':                                                                                                                     true
		'pub fn spawn_task[T](work fn () T) &Task[T]':                                                                                            true
		'pub fn (t &Task[T]) is_done() bool':                                                                                                     true
		'pub fn (mut t Task[T]) poll() ?T':                                                                                                       true
		'pub struct Theme':                                                                                                                       true
		'pub fn default_theme() Theme':                                                                                                           true
		'pub fn light_theme() Theme':                                                                                                             true
		'pub fn box(layout Layout, bg tui.Color, children []Node) Node':                                                                          true
		'pub fn text_label(text string, fg tui.Color) Node':                                                                                      true
		'pub fn progress_bar(width int, ratio f64) Node':                                                                                         true
		'pub struct SliderState':                                                                                                                 true
		'pub fn new_slider_state(min f64, max f64, step f64, value f64) SliderState':                                                             true
		'pub fn (s &SliderState) ratio() f64':                                                                                                    true
		'pub fn (mut s SliderState) set_value(v f64) bool':                                                                                       true
		'pub fn (mut s SliderState) adjust(delta f64) bool':                                                                                      true
		'pub fn (mut s SliderState) handle_key(code tui.KeyCode) bool':                                                                           true
		'pub fn (mut s SliderState) handle_mouse(e &tui.Event, box_x int, width int) bool':                                                       true
		'pub fn slider_node(state &SliderState, width int) Node':                                                                                 true
		'pub fn table_node(headers []string, rows [][]string, col_widths []int) Node':                                                            true
		'pub struct SpinnerState':                                                                                                                true
		'pub fn new_spinner() SpinnerState':                                                                                                      true
		'pub fn (s &SpinnerState) current() string':                                                                                              true
		'pub fn (mut s SpinnerState) advance() string':                                                                                           true
		'pub fn spinner_node(state &SpinnerState, label string) Node':                                                                            true
		'pub struct TabsState':                                                                                                                   true
		'pub fn new_tabs_state(labels []string) TabsState':                                                                                       true
		'pub fn (mut s TabsState) handle_key(code tui.KeyCode) bool':                                                                             true
		'pub fn (mut s TabsState) set_selected(i int) bool':                                                                                      true
		'pub fn tabs_node(state &TabsState) Node':                                                                                                true
		'pub fn tabs_node_t(state &TabsState, theme Theme) Node':                                                                                 true
		'pub struct ListState':                                                                                                                   true
		'pub fn new_list_state(items []string) ListState':                                                                                        true
		'pub fn (mut s ListState) handle_key(code tui.KeyCode) bool':                                                                             true
		'pub struct FocusState':                                                                                                                  true
		'pub fn (mut f FocusState) current(root &Node) ?&Node':                                                                                   true
		'pub fn (mut f FocusState) next(root &Node) ?&Node':                                                                                      true
		'pub fn (mut f FocusState) prev(root &Node) ?&Node':                                                                                      true
		'pub fn (mut f FocusState) handle_key(root &Node, e &tui.Event) ?&Node':                                                                  true
		'pub fn list_node(items []string, selected int, width int) Node':                                                                         true
		'pub fn list_node_t(items []string, selected int, width int, theme Theme) Node':                                                          true
		'pub fn (s &ListState) visible_range(height int) (int, int)':                                                                             true
		'pub fn list_node_window(items []string, selected int, width int, height int) Node':                                                      true
		'pub fn list_node_window_t(items []string, selected int, width int, height int, theme Theme) Node':                                       true
		'pub struct InputState':                                                                                                                  true
		'pub fn (mut s InputState) handle_key(code tui.KeyCode, input string) bool':                                                              true
		'pub fn (mut s InputState) handle_key_ex(code tui.KeyCode, input string, ctrl bool, alt bool) bool':                                      true
		'pub fn input_node(state &InputState) Node':                                                                                              true
		'pub fn input_node_width(state &InputState, width int) Node':                                                                             true
		'pub struct TextareaState':                                                                                                               true
		'pub fn (mut s TextareaState) handle_key(code tui.KeyCode, input string) bool':                                                           true
		'pub fn (mut s TextareaState) handle_key_ex(code tui.KeyCode, input string, ctrl bool, alt bool) bool':                                   true
		'pub fn textarea_node(state &TextareaState, width int, height int) Node':                                                                 true
		'pub struct SelectionState':                                                                                                              true
		'pub fn (mut s SelectionState) handle_mouse(e &tui.Event) bool':                                                                          true
		'pub fn (s &SelectionState) rect() (int, int, int, int)':                                                                                 true
		'pub fn (s &SelectionState) text(b &CellBuffer) string':                                                                                  true
		'pub struct ScrollState':                                                                                                                 true
		'pub fn (mut s ScrollState) scroll_by(dx int, dy int, content_w int, content_h int, view_w int, view_h int) bool':                        true
		'pub fn (mut s ScrollState) handle_wheel(e &tui.Event, content_w int, content_h int, view_w int, view_h int) bool':                       true
		'pub fn (mut s ScrollState) handle_mouse(e &tui.Event, box_x int, box_y int, content_w int, content_h int, view_w int, view_h int) bool': true
		'pub fn scrollbox_node(children []Node, width int, height int, state &ScrollState, content_w int, content_h int) Node':                   true
		'pub fn wrapped_text_node(text string, width int) Node':                                                                                  true
		'pub fn span_node(spans []Span) Node':                                                                                                    true
		'pub const sizing_max_content = -3':                                                                                                      true
		'pub enum TextAlign':                                                                                                                     true
		'pub fn sparkline_node(data []f64, width int) Node':                                                                                      true
		'pub fn sparkline_node_t(data []f64, width int, theme Theme) Node':                                                                       true
		'pub fn chart_node(data []f64, width int, height int) Node':                                                                              true
		'pub fn chart_node_t(data []f64, width int, height int, theme Theme) Node':                                                               true
		'pub struct ChartState':                                                                                                                  true
		'pub fn new_chart_state() ChartState':                                                                                                    true
		'pub fn (mut s ChartState) set_reveal(v f64)':                                                                                            true
		'pub fn (mut s ChartState) advance() f64':                                                                                                true
		'pub fn chart_state_node(state &ChartState, data []f64, width int, height int) Node':                                                     true
		'pub fn chart_state_node_t(state &ChartState, data []f64, width int, height int, theme Theme) Node':                                      true
		'pub fn gauge_node(label string, ratio f64, width int) Node':                                                                             true
		'pub fn gauge_node_t(label string, ratio f64, width int, theme Theme) Node':                                                              true
		'pub struct CheckboxState':                                                                                                               true
		'pub fn new_checkbox_state(checked bool) CheckboxState':                                                                                  true
		'pub fn (mut s CheckboxState) toggle()':                                                                                                  true
		'pub fn (mut s CheckboxState) handle_key(code tui.KeyCode) bool':                                                                         true
		'pub fn checkbox_node(state &CheckboxState, label string) Node':                                                                          true
		'pub fn checkbox_node_t(state &CheckboxState, label string, theme Theme) Node':                                                           true
		'pub struct RadioGroupState':                                                                                                             true
		'pub fn new_radio_group(options []string, selected int) RadioGroupState':                                                                 true
		'pub fn (mut s RadioGroupState) handle_key(code tui.KeyCode) bool':                                                                       true
		'pub fn (mut s RadioGroupState) set_selected(i int) bool':                                                                                true
		'pub fn radio_group_node(state &RadioGroupState) Node':                                                                                   true
		'pub fn radio_group_node_t(state &RadioGroupState, theme Theme) Node':                                                                    true
		'pub struct ToastState':                                                                                                                  true
		'pub fn new_toast(message string) ToastState':                                                                                            true
		'pub fn (mut s ToastState) show(message string)':                                                                                         true
		'pub fn (s &ToastState) visible() bool':                                                                                                  true
		'pub fn (mut s ToastState) advance() bool':                                                                                               true
		'pub fn toast_node(state &ToastState, width int) Node':                                                                                   true
		'pub fn toast_node_t(state &ToastState, width int, theme Theme) Node':                                                                    true
		'pub fn dialog_node(title string, body string, width int) Node':                                                                          true
		'pub fn dialog_node_t(title string, body string, width int, theme Theme) Node':                                                           true
		'pub struct ModalState':                                                                                                                  true
		'pub fn new_modal() ModalState':                                                                                                          true
		'pub fn (mut s ModalState) show()':                                                                                                       true
		'pub fn (mut s ModalState) hide()':                                                                                                       true
		'pub fn (s &ModalState) is_open() bool':                                                                                                  true
		'pub fn (mut s ModalState) advance() f64':                                                                                                true
		'pub fn modal_node(state &ModalState, title string, body string, width int) Node':                                                        true
		'pub fn modal_node_t(state &ModalState, title string, body string, width int, theme Theme) Node':                                         true
		'pub struct Canvas':                                                                                                                      true
		'pub fn new_canvas(width int, height int) Canvas':                                                                                        true
		'pub fn (mut c Canvas) set_pixel(x int, y int)':                                                                                          true
		'pub fn (mut c Canvas) clear()':                                                                                                          true
		'pub fn (mut c Canvas) line(x0 int, y0 int, x1 int, y1 int)':                                                                             true
		'pub fn (mut c Canvas) rect(x int, y int, w int, h int)':                                                                                 true
		'pub fn canvas_node(c &Canvas) Node':                                                                                                     true
		'pub fn canvas_node_t(c &Canvas, theme Theme) Node':                                                                                      true
		'pub struct SelectState':                                                                                                                 true
		'pub fn new_select(options []string, selected int) SelectState':                                                                          true
		'pub fn (mut s SelectState) open()':                                                                                                      true
		'pub fn (mut s SelectState) close()':                                                                                                     true
		'pub fn (mut s SelectState) toggle()':                                                                                                    true
		'pub fn (mut s SelectState) set_selected(i int) bool':                                                                                    true
		'pub fn (mut s SelectState) handle_key(code tui.KeyCode) bool':                                                                           true
		'pub fn select_node(state &SelectState) Node':                                                                                            true
		'pub fn select_node_t(state &SelectState, theme Theme) Node':                                                                             true
		'pub struct ChartSeries':                                                                                                                 true
		'pub fn chart_multi_node(series []ChartSeries, width int, height int) Node':                                                              true
		'pub fn chart_multi_node_t(series []ChartSeries, width int, height int, theme Theme) Node':                                               true
		'pub fn donut_node(ratio f64, width int, height int) Node':                                                                               true
		'pub fn donut_node_t(ratio f64, width int, height int, theme Theme) Node':                                                                true
		'pub fn snapshot_text(b &CellBuffer) string':                                                                                             true
		'pub fn snapshot_ansi(b &CellBuffer) string':                                                                                             true
		'pub fn contrast_fg(bg tui.Color) tui.Color':                                                                                             true
		'pub fn colorize_node(node Node, fg tui.Color, bg tui.Color) Node':                                                                       true
		'pub fn colorize_auto(node Node, bg tui.Color) Node':                                                                                     true
		'pub fn colorize_theme(node Node, theme Theme) Node':                                                                                     true
		'pub fn wrapped_spans_node(spans []Span, width int) Node':                                                                                true
		'pub struct CommandPaletteState':                                                                                                         true
		'pub fn new_command_palette(commands []string) CommandPaletteState':                                                                      true
		'pub fn (mut s CommandPaletteState) open()':                                                                                              true
		'pub fn (mut s CommandPaletteState) close()':                                                                                             true
		'pub fn (s &CommandPaletteState) is_open() bool':                                                                                         true
		'pub fn (s &CommandPaletteState) filtered() []string':                                                                                    true
		'pub fn (s &CommandPaletteState) selected() ?string':                                                                                     true
		'pub fn (mut s CommandPaletteState) handle_key(code tui.KeyCode, input string, ctrl bool, alt bool) bool':                                true
		'pub fn command_palette_node(state &CommandPaletteState) Node':                                                                           true
		'pub fn command_palette_node_t(state &CommandPaletteState, theme Theme) Node':                                                            true
		'pub fn bar_chart_node(data []f64, width int, height int) Node':                                                                          true
		'pub fn bar_chart_node_t(data []f64, width int, height int, theme Theme) Node':                                                           true
		'pub struct TableState':                                                                                                                  true
		'pub fn new_table(headers []string, rows [][]string) TableState':                                                                         true
		'pub fn (mut s TableState) set_selected(i int) bool':                                                                                     true
		'pub fn (mut s TableState) handle_key(code tui.KeyCode) bool':                                                                            true
		'pub fn (s &TableState) visible_range(height int) (int, int)':                                                                            true
		'pub fn table_state_node(state &TableState, height int) Node':                                                                            true
		'pub fn table_state_node_t(state &TableState, height int, theme Theme) Node':                                                             true
		'pub fn help_node(bindings []string) Node':                                                                                               true
		'pub fn help_node_t(bindings []string, theme Theme) Node':                                                                                true
		'pub struct LogViewerState':                                                                                                              true
		'pub fn new_log_viewer() LogViewerState':                                                                                                 true
		'pub fn (mut s LogViewerState) append(line string)':                                                                                      true
		'pub fn (s &LogViewerState) visible_range(height int) (int, int)':                                                                        true
		'pub fn (mut s LogViewerState) handle_key(code tui.KeyCode) bool':                                                                        true
		'pub fn log_viewer_node(state &LogViewerState, width int, height int) Node':                                                              true
		'pub fn log_viewer_node_t(state &LogViewerState, width int, height int, theme Theme) Node':                                               true
	}
}

// low_titles is usable but not promised: renderer plumbing
// (CellBuffer/diff/draw), layout measurement, and paint/geometry
// helpers for authors writing custom renderers or widgets.
fn low_titles() map[string]bool {
	return {
		'pub struct Cell':                                                                                                                                       true
		'pub fn blank_cell() Cell':                                                                                                                              true
		'pub struct CellBuffer':                                                                                                                                 true
		'pub type Cell = ll.Cell':                                                                                                                               true
		'pub type CellBuffer = ll.CellBuffer':                                                                                                                   true
		'pub fn new_cell_buffer(width int, height int) CellBuffer':                                                                                              true
		'pub fn (b &CellBuffer) get_cell(x int, y int) Cell':                                                                                                    true
		'pub fn (mut b CellBuffer) set_cell(x int, y int, cell Cell)':                                                                                           true
		'pub fn (mut b CellBuffer) set_text(x int, y int, text string, fg tui.Color, bg tui.Color)':                                                             true
		'pub fn (mut b CellBuffer) set_text_clipped(x int, y int, text string, fg tui.Color, bg tui.Color, clip_x0 int, clip_y0 int, clip_x1 int, clip_y1 int)': true
		'pub fn (mut b CellBuffer) fill_rect(x int, y int, w int, h int, cell Cell)':                                                                            true
		'pub fn (mut b CellBuffer) clear(cell Cell)':                                                                                                            true
		'pub fn (b &CellBuffer) clone() CellBuffer':                                                                                                             true
		'pub struct Change':                                                                                                                                     true
		'pub fn diff_cells(prev &CellBuffer, next &CellBuffer) []Change':                                                                                        true
		'pub struct DrawRun':                                                                                                                                    true
		'pub fn plan_runs(changes []Change) []DrawRun':                                                                                                          true
		'pub fn draw_changes(mut ctx &tui.Context, changes []Change)':                                                                                           true
		'pub fn natural_size(node &Node) (int, int)':                                                                                                            true
		'pub fn min_content_size(node &Node) (int, int)':                                                                                                        true
		'pub fn layout_root(mut root Node, width int, height int)':                                                                                              true
		'pub fn list_window_range(item_count int, selected int, height int) (int, int)':                                                                         true
		'pub fn input_cursor_screen_pos(root &Node, state &InputState) (int, int)':                                                                              true
		'pub fn textarea_visible_start(state &TextareaState, height int) int':                                                                                   true
		'pub fn textarea_cursor_screen_pos(root &Node, state &TextareaState) (int, int)':                                                                        true
		'pub fn scrollbar_geometry(content_h int, view_h int, offset_y int) (int, int)':                                                                         true
		'pub fn paint_node(mut b CellBuffer, node &Node, inherited tui.Color)':                                                                                  true
		'pub fn paint_ring(mut b CellBuffer, node &Node, effective tui.Color)':                                                                                  true
	}
}

fn parse_file(path string) []Entry {
	lines := (os.read_file(path) or { panic(err) }).split('\n')
	mut entries := []Entry{}
	mut pending := []string{}
	mut i := 0
	for i < lines.len {
		line := lines[i]
		trimmed := line.trim_space()
		if trimmed.starts_with('//') {
			pending << trimmed[2..].trim_space()
			i++
			continue
		}
		if trimmed.starts_with('pub ') {
			mut sig_lines := []string{}
			sig_lines << trimmed
			i++
			is_block := trimmed.contains('pub struct ') || trimmed.contains('pub enum ')
			// `pub const` and `pub type` are single-line declarations.
			is_single := trimmed.starts_with('pub type ') || trimmed.starts_with('pub const ')
			if is_block {
				for i < lines.len && lines[i].trim_space() != '}' {
					sig_lines << lines[i].trim_space()
					i++
				}
				if i < lines.len {
					sig_lines << '}'
					i++
				}
			} else if !is_single {
				for !sig_lines.last().ends_with('{') && i < lines.len {
					sig_lines << lines[i].trim_space()
					i++
				}
			}
			comment := pending.join('\n').trim_space()
			entries << Entry{
				title:     strip_suffix(sig_lines[0], ' {')
				signature: strip_suffix(sig_lines.join('\n'), ' {')
				comment:   comment
			}
			pending = []
			continue
		}
		pending = []
		i++
	}
	return entries
}

fn main() {
	if !os.is_dir('vtui') {
		eprintln('error: run from the repo root (vtui/ not found here)')
		exit(1)
	}
	files := ['app.v', 'cellbuffer.v', 'content.v', 'layout.v', 'reactive.v', 'theme.v', 'widgets.v']
	stable := stable_titles()
	low := low_titles()
	mut docs := []FileDocs{}
	mut seen := map[string]bool{}
	mut problems := []string{}
	for file in files {
		entries := parse_file('vtui/${file}')
		for e in entries {
			seen[e.title] = true
			in_stable := e.title in stable
			in_low := e.title in low
			if in_stable && in_low {
				problems << 'classified in BOTH tiers: ${e.title}'
			} else if !in_stable && !in_low {
				problems << 'unclassified public declaration in vtui/${file}: ${e.title} — add it to stable_titles() or low_titles() in docs/generate_docs.v'
			}
		}
		docs << FileDocs{
			file:    file
			entries: entries
		}
	}
	// Low-level submodule: every declaration there is Low-level by
	// construction. The grapheme utilities are implemented there but
	// skipped in the output: their public surface is the Stable
	// vtui wrappers in vtui/cellbuffer.v (identical titles).
	ll_skip := {
		'pub fn rune_width(r rune) int':             true
		'pub fn split_graphemes(s string) []string': true
		'pub fn grapheme_width(g string) int':       true
	}
	mut ll_entries := []Entry{}
	for e in parse_file('vtui/lowlevel/cellbuffer.v') {
		if e.title in ll_skip {
			continue
		}
		seen[e.title] = true
		if e.title !in low {
			problems << 'unclassified public declaration in vtui/lowlevel/cellbuffer.v (must be Low-level): ${e.title} — add it to low_titles() in docs/generate_docs.v'
		}
		ll_entries << e
	}
	for title in stable.keys() {
		if title !in seen {
			problems << 'stale Stable classification (not found in sources): ${title}'
		}
	}
	for title in low.keys() {
		if title !in seen {
			problems << 'stale Low-level classification (not found in sources): ${title}'
		}
	}
	if problems.len > 0 {
		for p in problems {
			eprintln('error: ${p}')
		}
		exit(1)
	}

	mut out := []string{}
	out << '# v-tui API reference'
	out << ''
	out << '> Generated by `v run docs/generate_docs.v` from the doc comments'
	out << '> in `vtui/*.v`. Do not edit manually — CI verifies this file is'
	out << '> in sync with the sources. Canonical docs: `v doc ./vtui`.'
	out << ''
	out << 'Consumers install the library with `v install --git'
	out << 'https://github.com/MinatoAka/v-tui` and import it as `v_tui.vtui`.'
	out << ''
	out << '## API stability tiers'
	out << ''
	out << 'The **public surface** of v-tui is: `App` and its callback types,'
	out << 'the widgets and their state types (`ListState`, `InputState`,'
	out << '`FocusState`, `SelectionState`, `TabsState`, `SliderState`,'
	out << '`SpinnerState`, `TextareaState`, `ScrollState`), `Theme`,'
	out << '`Node`/`Layout` as used to compose a scene, hit-test/focus'
	out << 'queries over a laid-out tree, text-width utilities, and the'
	out << 'reactive primitives (`Signal`, `Tracker`, `Task`).'
	out << ''
	out << '- **Stable API** — the surface above. Breaking changes land'
	out << '  only in major releases once v-tui reaches 1.0; before 1.0'
	out << '  they still happen, but are called out as breaking in the'
	out << '  CHANGELOG.'
	out << '- **Low-level API** — renderer plumbing (`CellBuffer`,'
	out << '  `diff_cells`, `plan_runs`, `draw_changes`), layout'
	out << '  measurement (`natural_size`, `layout_root`), and'
	out << '  paint/geometry helpers for custom renderers and widgets.'
	out << '  Usable (see `examples/hello`), but may change at any time.'
	out << '  Some Stable signatures reference Low-level types (e.g.'
	out << '  `SelectionState.text` takes a `&CellBuffer`); that does not'
	out << '  promote the Low-level type.'
	out << ''
	out << 'Since 1.0 the renderer plumbing lives in the'
	out << '`v_tui.vtui.lowlevel` submodule (see `examples/hello`);'
	out << 'Node-dependent paint/measurement helpers remain in `vtui`'
	out << 'but are still Low-level by tier. `vtui.Cell` and'
	out << '`vtui.CellBuffer` remain as type aliases into the'
	out << 'submodule. The generator fails CI when a public declaration'
	out << 'is not classified, so new API always gets a conscious tier.'
	out << ''
	for tier in ['stable', 'low'] {
		if tier == 'stable' {
			out << '## Stable API'
		} else {
			out << '## Low-level API'
		}
		out << ''
		for fd in docs {
			mut tier_entries := []Entry{}
			for e in fd.entries {
				if tier == 'stable' && e.title in stable {
					tier_entries << e
				}
				if tier == 'low' && e.title in low {
					tier_entries << e
				}
			}
			if tier_entries.len == 0 {
				continue
			}
			out << '### vtui/${fd.file}'
			out << ''
			for e in tier_entries {
				out << '#### `${e.title}`'
				out << ''
				if e.comment.len > 0 {
					out << e.comment
					out << ''
				}
				if e.signature.contains('\n') {
					out << '```v'
					out << e.signature
					out << '```'
					out << ''
				}
			}
		}
		if tier == 'low' && ll_entries.len > 0 {
			out << '### vtui/lowlevel/cellbuffer.v'
			out << ''
			for e in ll_entries {
				out << '#### `${e.title}`'
				out << ''
				if e.comment.len > 0 {
					out << e.comment
					out << ''
				}
				if e.signature.contains('\n') {
					out << '```v'
					out << e.signature
					out << '```'
					out << ''
				}
			}
		}
	}
	out << '## Known limitations'
	out << ''
	out << '- Primary support is Linux/Termux. Windows is best-effort (CI'
	out << '  compiles it and runs the unit tests natively; the interactive'
	out << '  runtime is untested there). macOS is untested. See the README.'
	out << '- Layout is flex-lite: no wrap/absolute positioning; text wrapping is'
	out << '  a widget, not a layout property.'
	out << '- Cells hold whole grapheme clusters; cursor position is grapheme-'
	out << '  indexed in Input. Full UAX #29 segmentation is approximated.'
	out << '- No focus gained/lost events (not exposed by term.ui); pasted text'
	out << '  arrives as ordinary chunked text input.'
	out << '- `term.ui` coalesces consecutive input bytes into one event — send'
	out << '  synthetic keys one at a time (with a small gap) in automation.'
	out << ''
	os.write_file('docs/api.md', out.join('\n'))!
	println('wrote docs/api.md')
}
