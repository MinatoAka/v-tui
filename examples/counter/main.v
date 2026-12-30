// Contoh counter v-tui: Signal[int] + Tracker (render-on-dirty).
// +/- atau Atas/Bawah mengubah nilai; q/Esc keluar.
// Jalankan: v -o counter examples/counter && ./examples/counter/counter
// (di mesin proot tambahkan -cc clang -d use_bundled_libgc)
import term.ui as tui
import vtui

struct App {
mut:
	tui     &tui.Context = unsafe { nil }
	prev    vtui.CellBuffer
	tracker vtui.Tracker
	count   vtui.Signal[int]
}

const indigo = tui.Color{ r: 63, g: 81, b: 181 }
const dark = tui.Color{ r: 24, g: 24, b: 30 }
const white = tui.Color{ r: 255, g: 255, b: 255 }

fn event(e &tui.Event, mut app App) {
	if e.typ != .key_down {
		return
	}
	match e.code {
		.escape, .q {
			exit(0)
		}
		.plus, .up {
			app.count.set(app.count.get() + 1)
		}
		.minus, .down {
			app.count.set(app.count.get() - 1)
		}
		else {}
	}
}

fn frame(mut app App) {
	width := app.tui.window_width
	height := app.tui.window_height
	if width <= 0 || height <= 0 {
		return
	}
	mut dirty := false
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
		mut b := vtui.new_cell_buffer(width, height)
		b.fill_rect(0, 0, width, height, vtui.Cell{
			ch: ` `
			fg: white
			bg: dark
		})
		b.fill_rect(10, 2, width - 20, 9, vtui.Cell{
			ch: ` `
			fg: white
			bg: indigo
		})
		b.set_text(13, 3, 'Counter (Signal + Tracker)', white, indigo)
		b.set_text(13, 5, 'count = ${app.count.get()}', white, indigo)
		b.set_text(13, 7, '+/- atau Atas/Bawah mengubah', white, indigo)
		b.set_text(13, 9, 'q atau Esc untuk keluar', white, indigo)
		vtui.draw_changes(mut app.tui, vtui.diff_cells(app.prev, b))
		app.prev = b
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
	}
	app.tui = tui.init(
		user_data:    app
		event_fn:     unsafe { EventFn(event) }
		frame_fn:     unsafe { FrameFn(frame) }
		hide_cursor:  true
		window_title: 'v-tui counter'
	)
	app.tui.run()!
}
