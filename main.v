// M4 demo: selain widget M3, ada Signal[T] + Tracker. Frame callback hanya
// me-render ulang bila tracker melihat versi sinyal berubah (atau state
// widget lain menandai kotor, atau resize); bila bersih, buffer tidak
// dibangun dan tidak ada output sama sekali.
// Routing key: Esc keluar; Tab siklus fokus Input->List->Counter;
// mengetik ke Input (fokus Input); j/k/Atas/Bawah ke List (fokus List,
// Atas/Bawah selalu); +/- ke Progress (fokus List) atau Counter (fokus
// Counter); Atas/Bawah ke Counter (fokus Counter).
import term.ui as tui
import vtui

struct App {
mut:
	tui      &tui.Context = unsafe { nil }
	prev     vtui.CellBuffer
	tracker  vtui.Tracker
	count    vtui.Signal[int]
	input    vtui.InputState
	list     vtui.ListState
	progress f64 = 0.5
	focus    int // 0=input, 1=list, 2=counter
	dirty    bool = true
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
		vtui.text_node('v-tui - M4 reactive'),
	])
	input_title := if app.focus == 0 { 'Input *aktif*:' } else { 'Input:' }
	list_title := if app.focus == 1 { 'List *aktif*:' } else { 'List:' }
	counter_title := if app.focus == 2 { 'Counter *aktif*:' } else { 'Counter:' }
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
			vtui.text_node(counter_title),
			vtui.text_node('count = ${app.count.get()}'),
			vtui.text_node('(Atas/Bawah atau +/-)'),
		]),
	])
	body := vtui.container_node(vtui.Layout{
		direction: .row
		grow:      1
		padding:   1
	}, [left, right])
	footer_text := match app.focus {
		0 { 'Fokus Input: ketik teks, Tab pindah fokus' }
		1 { 'Fokus List: j/k navigasi, +/- progress' }
		else { 'Fokus Counter: Atas/Bawah atau +/-' }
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
		app.focus = (app.focus + 1) % 3
		app.dirty = true
		return
	}
	match app.focus {
		0 {
			if e.code == .up || e.code == .down {
				if app.list.handle_key(e.code) {
					app.dirty = true
				}
				return
			}
			if app.input.handle_key(e.code, e.utf8) {
				app.dirty = true
			}
		}
		1 {
			match e.code {
				.plus {
					app.progress += 0.1
					if app.progress > 1 {
						app.progress = 1
					}
					app.dirty = true
				}
				.minus {
					app.progress -= 0.1
					if app.progress < 0 {
						app.progress = 0
					}
					app.dirty = true
				}
				else {
					if app.list.handle_key(e.code) {
						app.dirty = true
					}
				}
			}
		}
		else {
			// Fokus Counter: sengaja TIDAK menyetel app.dirty — render ulang
			// dipicu Tracker yang melihat version sinyal berubah.
			if e.code == .up || e.code == .plus {
				app.count.set(app.count.get() + 1)
			} else if e.code == .down || e.code == .minus {
				app.count.set(app.count.get() - 1)
			}
		}
	}
}

fn frame(mut app App) {
	width := app.tui.window_width
	height := app.tui.window_height
	if width <= 0 || height <= 0 {
		return
	}
	mut dirty := app.dirty
	if app.prev.width != width || app.prev.height != height {
		app.tui.clear()
		app.prev = vtui.new_cell_buffer(width, height)
		app.tracker.invalidate_all()
		dirty = true
	}
	if vtui.watch(mut app.tracker, 'count', &app.count) {
		dirty = true
	}
	if dirty {
		next := build_frame(app, width, height)
		vtui.draw_changes(mut app.tui, vtui.diff_cells(app.prev, next))
		app.prev = next
		app.dirty = false
	}
	app.tui.set_cursor_position(0, 0)
	app.tui.flush()
}

type EventFn = fn (&tui.Event, voidptr)
type FrameFn = fn (voidptr)

fn main() {
	mut app := &App{
		tracker: vtui.new_tracker()
		count:   vtui.signal(0)
		list:    vtui.new_list_state(['CellBuffer', 'Layout', 'Widget', 'Signal', 'Rilis'])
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
