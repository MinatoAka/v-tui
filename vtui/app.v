module vtui

import term.ui as tui

// SceneFn membangun pohon Node untuk satu frame.
pub type SceneFn = fn () Node

// KeyFn menangani satu key event. Mengembalikan true bila event ditangani
// dan frame perlu digambar ulang (App menandai kotor); false berarti
// serahkan ke perilaku default (Esc, dan q bila exit_on_q).
pub type KeyFn = fn (&tui.Event) bool

// DirtyFn memeriksa kondisi eksternal (mis. Tracker-based Signal) dan
// mengembalikan true bila frame perlu digambar ulang. Dipanggil sekali
// per frame dari frame callback.
pub type DirtyFn = fn () bool

// App adalah runtime aplikasi v-tui: event loop term.ui, layout pohon
// scene, paint ke CellBuffer, gambar hanya sel yang berubah.
pub struct App {
mut:
	tui_ctx &tui.Context = unsafe { nil }
	prev    CellBuffer
pub mut:
	scene       SceneFn = unsafe { nil }
	on_key      ?KeyFn
	dirty_check ?DirtyFn
	title       string = 'v-tui'
	exit_on_q   bool   = true
	dirty       bool   = true
}

// new_app membuat App dengan scene builder.
pub fn new_app(scene SceneFn) &App {
	return &App{
		scene: scene
	}
}

// mark_dirty menandai frame berikutnya wajib digambar ulang.
pub fn (mut a App) mark_dirty() {
	a.dirty = true
}

fn (a &App) call_dirty_check() bool {
	cb := a.dirty_check or { return false }
	return cb()
}

fn (a &App) call_on_key(e &tui.Event) bool {
	cb := a.on_key or { return false }
	return cb(e)
}

// check_dirty mengembalikan true bila flag dirty terpasang atau
// dirty_check melaporkan perubahan. dirty_check hanya dipanggil bila
// flag bersih (short-circuit), sehingga versi sinyal tidak terkorupsi.
pub fn (mut a App) check_dirty() bool {
	if a.dirty {
		return true
	}
	return a.call_dirty_check()
}

fn (mut a App) dispatch_key(e &tui.Event) {
	if e.typ != .key_down {
		return
	}
	if a.call_on_key(e) {
		a.dirty = true
		return
	}
	if e.code == .escape || (a.exit_on_q && e.code == .q) {
		exit(0)
	}
}

type AppEventFn = fn (&tui.Event, voidptr)
type AppFrameFn = fn (voidptr)

fn app_event(e &tui.Event, x voidptr) {
	mut a := unsafe { &App(x) }
	a.dispatch_key(e)
}

fn app_frame(x voidptr) {
	mut a := unsafe { &App(x) }
	width := a.tui_ctx.window_width
	height := a.tui_ctx.window_height
	if width <= 0 || height <= 0 {
		return
	}
	mut dirty := false
	if a.prev.width != width || a.prev.height != height {
		a.tui_ctx.clear()
		a.prev = new_cell_buffer(width, height)
		dirty = true
	}
	if a.check_dirty() {
		dirty = true
	}
	if dirty {
		mut root := a.scene()
		layout_root(mut root, width, height)
		mut b := new_cell_buffer(width, height)
		paint_node(mut b, root, tui.Color{})
		draw_changes(mut a.tui_ctx, diff_cells(a.prev, b))
		a.prev = b
		a.dirty = false
	}
	a.tui_ctx.set_cursor_position(0, 0)
	a.tui_ctx.flush()
}

// run memulai event loop (blocking sampai Esc/q atau on_key keluar sendiri).
pub fn (mut a App) run() ! {
	a.tui_ctx = tui.init(
		user_data:    a
		event_fn:     unsafe { AppEventFn(app_event) }
		frame_fn:     unsafe { AppFrameFn(app_frame) }
		hide_cursor:  true
		window_title: a.title
	)
	a.tui_ctx.run()!
}
