// M0 hello-world: teks statis di layar lewat primitif term.ui (L0).
// Keluar dengan q atau Esc.
import term.ui as tui

struct App {
mut:
	tui &tui.Context = unsafe { nil }
}

fn event(e &tui.Event, mut _ App) {
	if e.typ == .key_down && (e.code == .escape || e.code == .q) {
		exit(0)
	}
}

fn frame(mut app App) {
	app.tui.clear()
	app.tui.set_bg_color(r: 63, g: 81, b: 181)
	app.tui.draw_rect(17, 4, 62, 12)
	app.tui.reset_bg_color()
	app.tui.draw_text(20, 6, 'Halo dari v-tui!')
	app.tui.draw_text(20, 8, 'Framework TUI untuk V - M0 scaffold')
	app.tui.draw_text(20, 10, 'Tekan q atau Esc untuk keluar')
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
