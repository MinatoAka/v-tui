module vtui

import term.ui as tui

fn test_new_app_defaults() {
	mut a := new_app(fn () Node { return text_node('halo') })
	assert a.title == 'v-tui'
	assert a.exit_on_q
	assert a.dirty
	assert a.scene().text == 'halo'
}

fn test_dispatch_mouse_normalizes_coords_and_marks_dirty() {
	// Observe through a shared Signal pointer: captured mut scalars
	// are closure-owned copies and invisible to the outer scope.
	mut seen_v := signal(-1)
	mut seen := &seen_v
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.on_mouse = fn [seen] (e &tui.Event) bool {
		seen.set(e.x * 1000 + e.y)
		return true
	}
	a.dispatch_event(&tui.Event{
		typ: .mouse_down
		x:   5
		y:   3
	})
	// term.ui reports 1-based SGR coords; App hands over 0-based.
	assert seen.get() == 4002
	assert a.dirty
}

fn test_dispatch_mouse_unhandled_stays_clean() {
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.on_mouse = fn (e &tui.Event) bool { return false }
	a.dispatch_event(&tui.Event{
		typ:       .mouse_scroll
		x:         2
		y:         2
		direction: .down
	})
	assert !a.dirty
}

fn test_dispatch_resized_marks_dirty_and_notifies() {
	mut seen_v := signal(-1)
	mut seen := &seen_v
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.on_resize = fn [seen] (w int, h int) {
		seen.set(w * 1000 + h)
	}
	a.dispatch_event(&tui.Event{
		typ:    .resized
		width:  100
		height: 40
	})
	assert seen.get() == 100040
	assert a.dirty
}

fn test_dispatch_resized_without_hook_still_dirty() {
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.dispatch_event(&tui.Event{
		typ:    .resized
		width:  80
		height: 24
	})
	assert a.dirty
}

fn test_dispatch_key_up_marks_dirty_when_handled() {
	mut seen_v := signal(-1)
	mut seen := &seen_v
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.on_key_up = fn [seen] (e &tui.Event) bool {
		seen.set(int(e.code))
		return true
	}
	a.dispatch_event(&tui.Event{ typ: .key_up, code: .a })
	assert seen.get() == int(tui.KeyCode.a)
	assert a.dirty
	// unhandled key_up stays clean
	mut b := new_app(fn () Node { return text_node('x') })
	b.dirty = false
	b.dispatch_event(&tui.Event{ typ: .key_up, code: .a })
	assert !b.dirty
}

fn test_auto_focus_consumes_tab_before_on_key() {
	mut seen_v := signal(-1)
	mut seen := &seen_v
	mut root := container_node(Layout{ direction: .column }, [
		input_node(InputState{}),
		list_node(['x'], 0, 10),
	])
	layout_root(mut root, 20, 10)
	mut a := new_app(fn () Node { return text_node('x') })
	a.last_root = root
	a.auto_focus = true
	a.dirty = false
	a.on_key = fn [seen] (e &tui.Event) bool {
		seen.set(int(e.code))
		return true
	}
	a.dispatch_event(&tui.Event{ typ: .key_down, code: .tab })
	// App consumed the Tab itself: on_key untouched, focus advanced.
	assert seen.get() == -1
	assert a.focus.index == 1
	assert a.dirty
	a.dirty = false
	mut mods := unsafe { tui.Modifiers(0) }
	mods.set(.shift)
	a.dispatch_event(&tui.Event{ typ: .key_down, code: .tab, modifiers: mods })
	assert a.focus.index == 0
	assert a.dirty
}

fn test_auto_focus_off_passes_tab_to_on_key() {
	mut seen_v := signal(-1)
	mut seen := &seen_v
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.on_key = fn [seen] (e &tui.Event) bool {
		seen.set(int(e.code))
		return true
	}
	a.dispatch_event(&tui.Event{ typ: .key_down, code: .tab })
	assert seen.get() == int(tui.KeyCode.tab)
}

fn test_easing_functions() {
	assert ease_linear(0.25) == 0.25
	assert ease_linear(-1) == 0
	assert ease_linear(2) == 1
	assert ease_in_cubic(0) == 0
	assert ease_in_cubic(1) == 1
	assert ease_in_cubic(0.5) == 0.125
	assert ease_out_cubic(0.5) == 0.875
	assert ease_out_cubic(800) == 1
	assert ease_in_out_cubic(0) == 0
	assert ease_in_out_cubic(0.5) == 0.5
	assert ease_in_out_cubic(1) == 1
}

fn test_new_app_tick_defaults() {
	a := new_app(fn () Node { return text_node('x') })
	assert a.elapsed_ms == 0
	assert a.call_on_tick(10, 10) == false
}

fn test_new_app_cursor_defaults_hidden() {
	a := new_app(fn () Node { return text_node('x') })
	assert !a.show_cursor
	assert a.cursor_x == 0 && a.cursor_y == 0 && a.cursor_style == 0
}

fn test_new_app_mouse_defaults_off() {
	a := new_app(fn () Node { return text_node('x') })
	assert !a.mouse_enabled
}

fn test_check_dirty_flag() {
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	assert !a.check_dirty()
	a.mark_dirty()
	assert a.check_dirty()
}

fn test_check_dirty_uses_dirty_check_once_per_change() {
	mut sv := signal(0)
	mut s := &sv
	mut t := new_tracker()
	mut a := new_app(fn () Node { return text_node('x') })
	a.dirty = false
	a.dirty_check = fn [mut t, s] () bool { return watch(mut t, 'n', s) }
	// the first watch always returns true
	assert a.check_dirty()
	assert !a.check_dirty()
	s.set(1)
	assert a.check_dirty()
	assert !a.check_dirty()
}

fn test_check_dirty_flag_short_circuits_callback() {
	mut sv := signal(0)
	mut s := &sv
	mut t := new_tracker()
	mut a := new_app(fn () Node { return text_node('x') })
	// dirty is still true (default): the callback must not be called yet
	a.dirty_check = fn [mut t, s] () bool { return watch(mut t, 'n', s) }
	assert a.check_dirty()
	a.dirty = false
	// the version was not consumed by the short-circuit: first watch still true
	assert a.check_dirty()
	assert !a.check_dirty()
}
