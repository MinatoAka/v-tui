// Contoh hello-world v-tui: teks statis lewat CellBuffer + diff renderer.
// Jalankan: v -o hello examples/hello && ./examples/hello/hello
// (di mesin proot tambahkan -cc clang -d use_bundled_libgc)
import term.ui as tui
import vtui

struct App {
mut:
	tui  &tui.Context = unsafe { nil }
	prev vtui.CellBuffer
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
	mut b := vtui.new_cell_buffer(width, height)
	fg := tui.Color{ r: 255, g: 255, b: 255 }
	bg := tui.Color{ r: 63, g: 81, b: 181 }
	rx := if width > 46 { (width - 46) / 2 } else { 0 }
	b.fill_rect(rx, 4, 46, 9, vtui.Cell{
		ch: ` `
		fg: fg
		bg: bg
	})
	b.set_text(rx + 3, 6, 'Halo dari v-tui!', fg, bg)
	b.set_text(rx + 3, 8, 'Contoh examples/hello', fg, bg)
	b.set_text(rx + 3, 10, 'Tekan q atau Esc untuk keluar', fg, bg)
	vtui.draw_changes(mut app.tui, vtui.diff_cells(app.prev, b))
	app.prev = b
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
		window_title: 'v-tui hello'
	)
	app.tui.run()!
}
