module vtui

import term.ui as tui

// SceneFn builds the Node tree for one frame.
pub type SceneFn = fn () Node

// KeyFn handles one key event. It returns true when the event was
// handled and the frame needs a redraw (App marks itself dirty); false
// defers to the default behavior (Esc, and q when exit_on_q is set).
pub type KeyFn = fn (&tui.Event) bool

// DirtyFn checks external conditions (e.g. a Tracker-based Signal) and
// returns true when the frame needs a redraw. Called once per frame
// from the frame callback.
pub type DirtyFn = fn () bool

// App is the v-tui application runtime: the term.ui event loop, scene
// tree layout, painting into a CellBuffer, and drawing only changed cells.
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

// new_app creates an App with the given scene builder.
//
// V closures capture variables by copy, so callbacks should capture a
// pointer to your state struct (`fn [st]`, `fn [mut st]`) — a copied
// pointer still aliases the same pointee, keeping mutations visible
// across callbacks. Capturing a Signal value directly would snapshot
// a stale copy.
pub fn new_app(scene SceneFn) &App {
	return &App{
		scene: scene
	}
}

// mark_dirty flags the next frame for a redraw.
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

// check_dirty returns true when the dirty flag is set or dirty_check
// reports a change. dirty_check is only called when the flag is clear
// (short-circuit), so signal versions are never consumed spuriously.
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

// run starts the event loop (blocks until Esc/q or on_key exits itself).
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
