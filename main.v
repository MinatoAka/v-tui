// M2 hello-world: pohon box nested ditata layout flex-lite (row/column,
// grow, padding, ukuran eksplisit, align), lalu sel berubah saja yang
// digambar. Keluar dengan q atau Esc.
import term.ui as tui
import vtui

struct App {
mut:
	tui  &tui.Context = unsafe { nil }
	prev vtui.CellBuffer
}

const indigo = tui.Color{ r: 63, g: 81, b: 181 }
const dark = tui.Color{ r: 24, g: 24, b: 30 }
const blue = tui.Color{ r: 28, g: 60, b: 120 }
const slate = tui.Color{ r: 50, g: 50, b: 64 }
const white = tui.Color{ r: 255, g: 255, b: 255 }

fn painted(layout vtui.Layout, bg tui.Color, children []vtui.Node) vtui.Node {
	mut n := vtui.container_node(layout, children)
	n.bg = bg
	n.paint_bg = true
	return n
}

fn build_tree() vtui.Node {
	header := painted(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
	}, indigo, [
		vtui.text_node('v-tui - M2 layout flex-lite'),
	])
	left := painted(vtui.Layout{
		direction: .column
		width:     20
		padding:   1
	}, blue, [
		vtui.text_node('Box A'),
		vtui.text_node('fixed width 20'),
		vtui.text_node('padding 1'),
	])
	inner := painted(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
	}, indigo, [
		vtui.text_node('nested row'),
	])
	right := painted(vtui.Layout{
		direction: .column
		grow:      1
		padding:   1
	}, slate, [
		inner,
		vtui.text_node('Box B (grow)'),
		vtui.text_node('bar: [#####-----] 50%'),
	])
	body := vtui.container_node(vtui.Layout{
		direction: .row
		grow:      1
		padding:   1
	}, [left, right])
	footer := painted(vtui.Layout{
		direction: .row
		height:    3
		padding:   1
		align:     .center
		justify:   .center
	}, indigo, [
		vtui.text_node('Tekan q atau Esc untuk keluar'),
	])
	mut root := painted(vtui.Layout{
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

fn build_frame(width int, height int) vtui.CellBuffer {
	mut b := vtui.new_cell_buffer(width, height)
	if width <= 0 || height <= 0 {
		return b
	}
	mut root := build_tree()
	vtui.layout_root(mut root, width, height)
	paint_node(mut b, root, tui.Color{})
	return b
}

fn event(e &tui.Event, mut _ App) {
	if e.typ == .key_down && (e.code == .escape || e.code == .q) {
		exit(0)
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
	next := build_frame(width, height)
	vtui.draw_changes(mut app.tui, vtui.diff_cells(app.prev, next))
	app.prev = next
	app.tui.set_cursor_position(0, 0)
	app.tui.flush()
}

type EventFn = fn (&tui.Event, voidptr)
type FrameFn = fn (voidptr)

fn main() {
	mut app := &App{}
	app.tui = tui.init(
		user_data:    app
		event_fn:     unsafe { EventFn(event) }
		frame_fn:     unsafe { FrameFn(frame) }
		hide_cursor:  true
		window_title: 'v-tui'
	)
	app.tui.run()!
}
