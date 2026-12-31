module vtui

import term.ui as tui
import time
import vtui.lowlevel as ll

// SceneFn builds the Node tree for one frame.
pub type SceneFn = fn () Node

// KeyFn handles one key event. It returns true when the event was
// handled and the frame needs a redraw (App marks itself dirty); false
// defers to the default behavior (Esc, and q when exit_on_q is set).
pub type KeyFn = fn (&tui.Event) bool

// MouseFn handles one mouse event (down/up/drag/move/scroll). It returns
// true when handled (App marks itself dirty). The event App hands over
// is a copy whose x/y are normalized to 0-based buffer coordinates
// (term.ui reports raw 1-based SGR coordinates). Hit-test handlers
// against `last_root` with hit_test.
pub type MouseFn = fn (&tui.Event) bool

// ResizeFn is notified with the new terminal size (in cells) when a
// resize event arrives. App always marks the frame dirty on resize
// regardless of this hook; it exists for apps that cache size-derived
// state of their own.
pub type ResizeFn = fn (int, int)

// TickFn is called once per frame with the elapsed milliseconds since
// the App started and the delta since the previous frame. Returning
// true marks the frame dirty (the usual way animations advance).
pub type TickFn = fn (i64, i64) bool

fn clamp01(t f64) f64 {
	if t < 0 {
		return 0
	}
	if t > 1 {
		return 1
	}
	return t
}

// ease_linear returns t clamped to 0..1.
pub fn ease_linear(t f64) f64 {
	return clamp01(t)
}

// ease_in_cubic returns t^3 clamped to 0..1.
pub fn ease_in_cubic(t f64) f64 {
	c := clamp01(t)
	return c * c * c
}

// ease_out_cubic returns 1-(1-t)^3 clamped to 0..1.
pub fn ease_out_cubic(t f64) f64 {
	c := 1 - clamp01(t)
	return 1 - c * c * c
}

// ease_in_out_cubic returns the cubic in-out easing of t clamped to 0..1.
pub fn ease_in_out_cubic(t f64) f64 {
	c := clamp01(t)
	if c < 0.5 {
		return 4 * c * c * c
	}
	d := -2 * c + 2
	return 1 - d * d * d / 2
}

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
	scene  SceneFn = unsafe { nil }
	on_key ?KeyFn
	// on_key_up receives key-release events where the terminal reports
	// them (kitty keyboard protocol); legacy terminals only ever send
	// key_down, so handlers must not depend on releases arriving.
	on_key_up     ?KeyFn
	on_mouse      ?MouseFn
	on_resize     ?ResizeFn
	dirty_check   ?DirtyFn
	title         string = 'v-tui'
	exit_on_q     bool   = true
	mouse_enabled bool
	dirty         bool = true
	// show_cursor keeps the real terminal cursor visible at
	// (cursor_x, cursor_y) in 0-based buffer coordinates; the default
	// (false) parks it at the top-left corner, hidden by hide_cursor
	// init. cursor_style is a DECSCUSR code (0 = terminal default,
	// 1 blinking block, 2 steady block, 3 blinking underline,
	// 4 steady underline, 5 blinking bar, 6 steady bar); 0 = unset.
	show_cursor  bool
	cursor_x     int
	cursor_y     int
	cursor_style int
	// last_root is the most recently laid-out scene tree (for hit_test
	// from mouse handlers); zero Node before the first frame.
	last_root Node
	// auto_focus makes the App itself consume Tab/Shift-Tab to cycle
	// `focus` through the focusable nodes of last_root before on_key
	// sees them. focus_ring additionally paints the focus border
	// around the focused node's rect after each scene paint.
	auto_focus bool
	focus_ring bool
	focus      FocusState
	// text_select lets the App capture mouse text selections itself
	// (events not consumed by on_mouse feed `selection`, and the
	// selected cells are inverted during paint). Read the result via
	// selection.text(buffer) or selection.rect().
	text_select bool
	selection   SelectionState
	// on_tick, when set, runs every frame before the dirty check.
	on_tick ?TickFn
	// elapsed_ms is the cumulative milliseconds since the first frame.
	elapsed_ms i64
mut:
	last_tick_ms i64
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

fn (a &App) call_on_tick(elapsed i64, delta i64) bool {
	cb := a.on_tick or { return false }
	return cb(elapsed, delta)
}

fn (a &App) call_on_key_up(e &tui.Event) bool {
	cb := a.on_key_up or { return false }
	return cb(e)
}

fn (a &App) call_on_mouse(e &tui.Event) bool {
	cb := a.on_mouse or { return false }
	return cb(e)
}

fn (a &App) call_on_resize(width int, height int) {
	cb := a.on_resize or { return }
	cb(width, height)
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

fn (mut a App) dispatch_event(e &tui.Event) {
	if e.typ == .key_down {
		if a.auto_focus && e.code == .tab {
			if _ := a.focus.handle_key(&a.last_root, e) {
				a.dirty = true
				return
			}
		}
		if a.call_on_key(e) {
			a.dirty = true
			return
		}
		if e.code == .escape || (a.exit_on_q && e.code == .q) {
			exit(0)
		}
		return
	}
	if e.typ == .resized {
		a.dirty = true
		a.call_on_resize(e.width, e.height)
		return
	}
	if e.typ == .key_up {
		if a.call_on_key_up(e) {
			a.dirty = true
		}
		return
	}
	match e.typ {
		.mouse_down, .mouse_up, .mouse_drag, .mouse_move, .mouse_scroll {
			// Event fields are immutable; rebuild with 0-based coords.
			ev := tui.Event{
				typ:       e.typ
				x:         if e.x > 0 { e.x - 1 } else { 0 }
				y:         if e.y > 0 { e.y - 1 } else { 0 }
				button:    e.button
				direction: e.direction
				code:      e.code
				modifiers: e.modifiers
				ascii:     e.ascii
				utf8:      e.utf8
				width:     e.width
				height:    e.height
			}
			mut handled := a.call_on_mouse(&ev)
			if !handled && a.text_select {
				handled = a.selection.handle_mouse(&ev)
			}
			if handled {
				a.dirty = true
			}
		}
		else {}
	}
}

type AppEventFn = fn (&tui.Event, voidptr)
type AppFrameFn = fn (voidptr)

fn app_event(e &tui.Event, x voidptr) {
	mut a := unsafe { &App(x) }
	a.dispatch_event(e)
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
		a.prev = ll.new_cell_buffer(width, height)
		dirty = true
	}
	now_ms := time.now().unix_nano() / 1_000_000
	if a.last_tick_ms == 0 {
		a.last_tick_ms = now_ms
	}
	delta := now_ms - a.last_tick_ms
	a.last_tick_ms = now_ms
	a.elapsed_ms += delta
	if a.call_on_tick(a.elapsed_ms, delta) {
		dirty = true
	}
	if a.check_dirty() {
		dirty = true
	}
	if dirty {
		mut root := a.scene()
		layout_root(mut root, width, height)
		a.last_root = root
		mut b := ll.new_cell_buffer(width, height)
		paint_node(mut b, root, tui.Color{})
		if a.focus_ring {
			if focused := a.focus.current(&a.last_root) {
				ring_bg := if focused.paint_bg { focused.bg } else { tui.Color{} }
				paint_ring(mut b, focused, ring_bg)
			}
		}
		if a.text_select && a.selection.has {
			sx0, sy0, sx1, sy1 := a.selection.rect()
			for yy in sy0 .. sy1 {
				for xx in sx0 .. sx1 {
					mut c := b.get_cell(xx, yy)
					c.inverse = true
					b.set_cell(xx, yy, c)
				}
			}
		}
		ll.draw_changes(mut a.tui_ctx, ll.diff_cells(a.prev, b))
		a.prev = b
		a.dirty = false
	}
	if a.show_cursor {
		if a.cursor_style > 0 {
			a.tui_ctx.write('\x1b[${a.cursor_style} q')
		}
		a.tui_ctx.set_cursor_position(a.cursor_x + 1, a.cursor_y + 1)
		a.tui_ctx.show_cursor()
	} else {
		a.tui_ctx.set_cursor_position(0, 0)
	}
	a.tui_ctx.flush()
}

// run starts the event loop (blocks until Esc/q or on_key exits itself).
pub fn (mut a App) run() ! {
	a.tui_ctx = tui.init(
		user_data:     a
		event_fn:      unsafe { AppEventFn(app_event) }
		frame_fn:      unsafe { AppFrameFn(app_frame) }
		hide_cursor:   true
		window_title:  a.title
		mouse_enabled: a.mouse_enabled
	)
	a.tui_ctx.run()!
}
