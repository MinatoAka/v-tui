// M3 demo: widget Box/Text/Input/List/Progress di atas layout flex-lite.
// Routing key: Esc keluar; Tab ganti fokus Input<->List; Up/Down selalu ke
// List; +/- mengatur Progress (saat fokus List); mengetik masuk ke Input
// (saat fokus Input). j/k menavigasi List saat fokus List.
import term.ui as tui
import vtui

struct App {
mut:
	tui         &tui.Context = unsafe { nil }
	prev        vtui.CellBuffer
	input       vtui.InputState
	list        vtui.ListState
	progress    f64  = 0.5
	focus_input bool = true
}

const indigo = tui.Color{ r: 63, g: 81, b: 181 }
const dark = tui.Color{ r: 24, g: 24, b: 30 }
const blue = tui.Color{ r: 28, g: 60, b: 120 }
const slate = tui.Color{ r: 50, g: 50, b: 64 }
const white = tui.Color{ r: 255, g: 255, b: 255 }

fn build_tree(app &App) vtui.Node {
	header := vtui.box(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
	}, indigo, [
		vtui.text_node('v-tui - M3 widgets'),
	])
	input_title := if app.focus_input { 'Input *aktif*:' } else { 'Input:' }
	list_title := if app.focus_input { 'List:' } else { 'List *aktif*:' }
	left := vtui.container_node(vtui.Layout{
		direction: .column
		width:     34
		padding:   1
	}, [
		vtui.box(vtui.Layout{
			direction: .column
			height:    5
			padding:   1
		}, slate, [
			vtui.text_node(input_title),
			vtui.input_node(app.input),
			vtui.text_node('(ketik teks di sini)'),
		]),
		vtui.box(vtui.Layout{
			direction: .column
			grow:      1
			padding:   1
		}, slate, [
			vtui.text_node(list_title),
			vtui.list_node(app.list.items, app.list.selected, 28),
		]),
	])
	percent := int(app.progress * 100 + 0.5)
	right := vtui.container_node(vtui.Layout{
		direction: .column
		grow:      1
		padding:   1
	}, [
		vtui.box(vtui.Layout{
			direction: .column
			height:    6
			padding:   1
		}, slate, [
			vtui.text_node('Progress (+/- saat fokus List):'),
			vtui.progress_bar(20, app.progress),
			vtui.text_node('nilai: ${percent}%'),
		]),
		vtui.box(vtui.Layout{
			direction: .column
			grow:      1
			padding:   1
		}, blue, [
			vtui.text_node('Bantuan key:'),
			vtui.text_node('Esc        keluar'),
			vtui.text_node('Tab        ganti fokus'),
			vtui.text_node('Atas/Bawah pilih item'),
			vtui.text_node('j/k        navigasi (fokus List)'),
			vtui.text_node('+/-        progress (fokus List)'),
		]),
	])
	body := vtui.container_node(vtui.Layout{
		direction: .row
		grow:      1
		padding:   1
	}, [left, right])
	footer_text := if app.focus_input {
		'Fokus Input: ketik teks, Tab pindah ke List'
	} else {
		'Fokus List: j/k + +/- , Tab pindah ke Input'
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
	mut root := vtui.box(vtui.Layout{
		direction: .column
		align:     .stretch
	}, dark, [header, body, footer])
	return root
}

// paint_node menggambar node dan turunannya ke buffer; bg teks mewarisi
// bg efektif terdekat di atasnya.
fn paint_node(mut b vtui.CellBuffer, node &vtui.Node, inherited tui.Color) {
	effective := if node.paint_bg { node.bg } else { inherited }
	if node.paint_bg {
		b.fill_rect(node.x, node.y, node.w, node.h, vtui.Cell{
			ch: ` `
			fg: white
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

fn build_frame(app &App, width int, height int) vtui.CellBuffer {
	mut b := vtui.new_cell_buffer(width, height)
	if width <= 0 || height <= 0 {
		return b
	}
	mut root := build_tree(app)
	vtui.layout_root(mut root, width, height)
	paint_node(mut b, root, tui.Color{})
	return b
}

fn event(e &tui.Event, mut app App) {
	if e.typ != .key_down {
		return
	}
	if e.code == .escape {
		exit(0)
	}
	if e.code == .tab {
		app.focus_input = !app.focus_input
		return
	}
	if e.code == .up || e.code == .down {
		app.list.handle_key(e.code)
		return
	}
	if app.focus_input {
		app.input.handle_key(e.code, e.utf8)
		return
	}
	match e.code {
		.plus {
			app.progress += 0.1
			if app.progress > 1 {
				app.progress = 1
			}
		}
		.minus {
			app.progress -= 0.1
			if app.progress < 0 {
				app.progress = 0
			}
		}
		else {
			app.list.handle_key(e.code)
		}
	}
}

fn frame(mut app App) {
	width := app.tui.window_width
	height := app.tui.window_height
	if width <= 0 || height <= 0 {
		return
	}
	if app.prev.width != width || app.prev.height != height {
		app.tui.clear()
		app.prev = vtui.new_cell_buffer(width, height)
	}
	next := build_frame(app, width, height)
	vtui.draw_changes(mut app.tui, vtui.diff_cells(app.prev, next))
	app.prev = next
	app.tui.set_cursor_position(0, 0)
	app.tui.flush()
}

type EventFn = fn (&tui.Event, voidptr)
type FrameFn = fn (voidptr)

fn main() {
	mut app := &App{
		list: vtui.new_list_state(['CellBuffer', 'Layout', 'Widget', 'Signal', 'Rilis'])
	}
	app.tui = tui.init(
		user_data:    app
		event_fn:     unsafe { EventFn(event) }
		frame_fn:     unsafe { FrameFn(frame) }
		hide_cursor:  true
		window_title: 'v-tui'
	)
	app.tui.run()!
}
