// M4 demo on top of the vtui App facade: the scene is built from
// DemoState, keys are handled by on_key, and the count signal triggers
// redraws via dirty_check. Routing: Tab cycles Input->List->Counter
// focus; typing goes to Input; j/k/Up/Down to List; +/- to Progress
// (List focus); counter keys only mutate the Signal (redraw purely
// from the Tracker).
import term.ui as tui
import vtui

struct DemoState {
mut:
	input           vtui.TextareaState
	list            vtui.ListState
	slider          vtui.SliderState
	focus           int // 0=input, 1=list, 2=counter (synced from FocusState)
	count           vtui.Signal[int]
	tracker         vtui.Tracker
	scroll          vtui.ScrollState
	theme           vtui.Theme
	tabs            vtui.TabsState
	spinner         vtui.SpinnerState
	spinner_last_ms i64
	chart           vtui.ChartState
	modal           vtui.ModalState
	toast           vtui.ToastState
	select          vtui.SelectState
	palette         vtui.CommandPaletteState
}

const chart_data = [1.0, 3.0, 2.0, 5.0, 4.0, 7.0, 6.0, 9.0, 8.0, 11.0]

const indigo = tui.Color{ r: 63, g: 81, b: 181 }
const dark = tui.Color{ r: 24, g: 24, b: 30 }
const blue = tui.Color{ r: 28, g: 60, b: 120 }
const slate = tui.Color{ r: 50, g: 50, b: 64 }

fn build_tree(st &DemoState) vtui.Node {
	mut badge := vtui.colorize_auto(vtui.spinner_node(st.spinner, 'v0.9'), indigo)
	badge.layout.absolute = true
	badge.layout.offset_x = 62
	badge.layout.offset_y = 0
	header := vtui.box(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
	}, indigo, [
		vtui.span_node([
			vtui.Span{ text: 'v-tui - demo App facade ' },
			vtui.Span{
				text:   '你好'
				fg:     tui.Color{ r: 255, g: 235, b: 150 }
				has_fg: true
				bold:   true
			},
		]),
		badge,
	])
	input_title := if st.focus == 0 { 'Input *active*:' } else { 'Input:' }
	list_title := if st.focus == 1 { 'List *active*:' } else { 'List:' }
	counter_title := if st.focus == 2 { 'Counter *active*:' } else { 'Counter:' }
	mut count_node := vtui.text_node('count = ${st.count.get()}')
	count_node.italic = true
	count_node.underline = true
	mut left := vtui.container_node(vtui.Layout{
		direction: .column
		width:     34
		padding:   1
		gap:       1
	}, [
		vtui.box(vtui.Layout{
			direction: .column
			height:    7
			padding:   1
		}, slate, [
			vtui.text_node(input_title),
			vtui.textarea_node(st.input, 24, 3),
			vtui.text_node('(type text here)'),
		]),
		vtui.box(vtui.Layout{
			direction: .column
			grow:      1
			padding:   1
		}, slate, [
			vtui.text_node(list_title),
			vtui.list_node_window_t(st.list.items, st.list.selected, 28, 3, st.theme),
		]),
	])
	percent := int(st.slider.ratio() * 100 + 0.5)
	mut scroll_rows := []vtui.Node{}
	for i in 0 .. 10 {
		scroll_rows << vtui.text_node('scroll line ${i}')
	}
	mut wave := vtui.new_canvas(34, 3)
	wave_y := [6, 3, 1, 4, 8, 10, 7, 4, 2, 5, 9, 11]
	for i in 0 .. wave_y.len - 1 {
		wave.line(i * 5, wave_y[i], (i + 1) * 5, wave_y[i + 1])
	}
	mut right := vtui.container_node(vtui.Layout{
		direction: .column
		grow:      1
		padding:   1
	}, [
		vtui.box(vtui.Layout{
			direction: .column
			height:    6
			padding:   1
		}, slate, [
			vtui.text_node('Progress (+/- when List is focused):'),
			vtui.slider_node(st.slider, 22),
			vtui.text_node('value: ${percent}%'),
		]),
		vtui.box(vtui.Layout{
			direction: .column
			grow:      1
			padding:   1
		}, blue, if st.tabs.selected == 0 {
			[
				vtui.tabs_node_t(st.tabs, st.theme),
				vtui.text_node(counter_title),
				count_node,
				vtui.text_node('(Up/Down or +/-, Left/Right tabs)'),
				vtui.scrollbox_node(scroll_rows, 36, 4, st.scroll, 36, 10),
				vtui.sparkline_node_t(chart_data, 30, st.theme),
				vtui.gauge_node_t('RAM', st.slider.ratio(), 30, st.theme),
				vtui.select_node_t(st.select, st.theme),
			]
		} else {
			[
				vtui.tabs_node_t(st.tabs, st.theme),
				vtui.markdown_node('# About v-tui\n\n- **tabs**, spinner & **chart**\n- `code_block_node` renders source\n- [docs](https://github.com/MinatoAka/v-tui)', 34),
				vtui.chart_state_node_t(st.chart, chart_data, 34, 5, st.theme),
				vtui.canvas_node_t(wave, st.theme),
				vtui.bar_chart_node_t(chart_data, 34, 4, st.theme),
			]
		}),
	])
	right.children[1].focusable = true
	right.children[1].id = 'counter'
	body := vtui.container_node(vtui.Layout{
		direction: .row
		grow:      1
		padding:   1
		gap:       1
		wrap:      true
	}, [left, right])
	footer_text := match st.focus {
		0 { 'Input focused: type text, Tab switches focus' }
		1 { 'List focused: j/k navigate, +/- progress' }
		else { 'Counter focused: Up/Down or +/-' }
	}
	footer := vtui.box(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
		justify:   .center
	}, indigo, [
		vtui.text_node(footer_text),
	])
	mut modal := vtui.modal_node_t(st.modal, 'Dialog',
		'Modal demo: themed border, focus ring,\nand an eased reveal.', 38, st.theme)
	modal.layout.absolute = true
	modal.layout.offset_x = 21
	modal.layout.offset_y = 5
	mut palette := vtui.command_palette_node_t(st.palette, st.theme)
	palette.layout.absolute = true
	palette.layout.offset_x = 21
	palette.layout.offset_y = 5
	mut toast := vtui.toast_node_t(st.toast, 46, st.theme)
	toast.layout.absolute = true
	toast.layout.offset_x = 30
	toast.layout.offset_y = 3
	return vtui.box(vtui.Layout{
		direction: .column
		align:     .stretch
	}, dark, [header, body, footer, modal, palette, toast])
}

fn demo_key(mut st &DemoState, mut app &vtui.App, e &tui.Event) bool {
	// Focus cycling itself is owned by the App (auto_focus consumes
	// Tab/Shift-Tab before on_key); here we only mirror the focused
	// node's id into the demo's mode for routing keys.
	if cur := app.focus.current(&app.last_root) {
		match cur.id {
			'input' { st.focus = 0 }
			'list', 'slider' { st.focus = 1 }
			'counter', 'tabs', 'scrollbox' { st.focus = 2 }
			'select' { return st.select.handle_key(e.code) }
			else {}
		}
	}
	if st.focus == 0 {
		cx, cy := vtui.textarea_cursor_screen_pos(&app.last_root, st.input)
		app.show_cursor = true
		app.cursor_x = cx
		app.cursor_y = cy
		app.cursor_style = 5
	} else {
		app.show_cursor = false
	}
	if st.modal.is_open() {
		if e.code == .escape || e.code == .enter {
			st.modal.hide()
			st.toast.show('Dialog closed')
			return true
		}
		return true
	}
	if st.palette.is_open() {
		handled := st.palette.handle_key(e.code, e.utf8, e.modifiers.has(.ctrl),
			e.modifiers.has(.alt))
		if !st.palette.is_open() {
			if cmd := st.palette.selected() {
				st.toast.show('Ran: ${cmd}')
			}
		}
		return handled
	}
	if st.focus != 0 {
		if e.code == .p {
			st.palette.open()
			return true
		}
		if e.code == .m {
			st.modal.show()
			return true
		}
		if e.code == .t {
			st.toast.show('Hello from toast')
			return true
		}
	}
	if e.code == .escape {
		return false
	}
	match st.focus {
		0 {
			if e.code == .up || e.code == .down {
				st.list.handle_key(e.code)
				return true
			}
			return st.input.handle_key_ex(e.code, e.utf8, e.modifiers.has(.ctrl),
				e.modifiers.has(.alt))
		}
		1 {
			if e.code == .q {
				return false
			}
			match e.code {
				.plus {
					st.slider.adjust(0.1)
					return true
				}
				.minus {
					st.slider.adjust(-0.1)
					return true
				}
				else {
					st.list.handle_key(e.code)
					return true
				}
			}
		}
		else {
			if e.code == .left || e.code == .right || e.code == .h || e.code == .l {
				return st.tabs.handle_key(e.code)
			}
			// Counter: return false — the redraw is triggered by
			// dirty_check->watch, not by on_key's dirty flag.
			if e.code == .up || e.code == .plus {
				st.count.set(st.count.get() + 1)
			} else if e.code == .down || e.code == .minus {
				st.count.set(st.count.get() - 1)
			}
			return false
		}
	}
}

// demo_mouse: wheel moves the list selection; clicking a list row
// selects it (rows carry ids 'item:<index>', hit-tested against the
// App's last laid-out tree). Coordinates arrive normalized to 0-based.
fn demo_mouse(mut st &DemoState, app &vtui.App, e &tui.Event) bool {
	hid := vtui.hit_id(&app.last_root, e.x, e.y)
	if hid == 'scrollbox' || hid == 'scrollbar' {
		box_node := vtui.find_by_id(&app.last_root, 'scrollbox') or { return false }
		return st.scroll.handle_mouse(e, box_node.x, box_node.y, 36, 10, box_node.w,
			box_node.h)
	}
	if e.typ == .mouse_scroll {
		if e.direction == .down {
			st.list.handle_key(.down)
			return true
		}
		if e.direction == .up {
			st.list.handle_key(.up)
			return true
		}
		return false
	}
	if e.typ != .mouse_down && e.typ != .mouse_drag {
		return false
	}
	hit := vtui.hit_test(&app.last_root, e.x, e.y) or { return false }
	if hit.id.len > 4 && hit.id[..4] == 'tab:' {
		idx := hit.id[4..].int()
		return st.tabs.set_selected(idx)
	}
	if hit.id == 'slider' {
		return st.slider.handle_mouse(e, hit.x, hit.w)
	}
	if hit.id.len > 5 && hit.id[..5] == 'item:' {
		idx := hit.id[5..].int()
		if idx >= 0 && idx < st.list.items.len && idx != st.list.selected {
			st.list.selected = idx
			return true
		}
	}
	return false
}

fn main() {
	mut st := &DemoState{
		input:   vtui.TextareaState{
			text:        'multi\nline\ntext'
			cursor_line: 2
			cursor_col:  4
		}
		slider:  vtui.new_slider_state(0, 1, 0, 0.5)
		theme:   vtui.default_theme()
		tabs:    vtui.new_tabs_state(['Counter', 'About'])
		spinner: vtui.new_spinner()
		toast:   vtui.new_toast('Welcome — press M for dialog, T for toast')
		select:  vtui.new_select(['Dark', 'Light', 'Solarized'], 0)
		palette: vtui.new_command_palette(['Toggle dialog', 'Show toast', 'About tab', 'Reset counter'])
		count:   vtui.signal(0)
		tracker: vtui.new_tracker()
		list:    vtui.new_list_state([
			'CellBuffer',
			'Layout',
			'Widget',
			'Signal',
			'Mouse',
			'Wrap',
			'Scroll',
			'Bench',
			'Docs',
			'Rilis',
		])
	}
	mut app := vtui.new_app(fn [st] () vtui.Node { return build_tree(st) })
	app.on_key = fn [mut st, mut app] (e &tui.Event) bool { return demo_key(mut st, mut app, e) }
	app.on_tick = fn [mut st] (elapsed i64, _ i64) bool {
		if elapsed - st.spinner_last_ms >= 100 {
			st.spinner_last_ms = elapsed
			st.spinner.advance()
			st.chart.advance()
			if st.chart.reveal >= 1.0 {
				st.chart.set_reveal(0)
			}
			st.modal.advance()
			st.toast.advance()
			return true
		}
		return false
	}
	app.dirty_check = fn [st] () bool {
		return vtui.watch(mut st.tracker, 'count', &st.count)
	}
	app.mouse_enabled = true
	app.text_select = true
	app.auto_focus = true
	app.focus_ring = true
	app.on_mouse = fn [mut st, app] (e &tui.Event) bool { return demo_mouse(mut st, app, e) }
	app.title = 'v-tui demo'
	app.run()!
}
