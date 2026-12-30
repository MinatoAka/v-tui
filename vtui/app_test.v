module vtui

fn test_new_app_defaults() {
	mut a := new_app(fn () Node { return text_node('halo') })
	assert a.title == 'v-tui'
	assert a.exit_on_q
	assert a.dirty
	assert a.scene().text == 'halo'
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
	// watch pertama selalu true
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
	// dirty masih true (default): callback tidak boleh dipanggil dulu
	a.dirty_check = fn [mut t, s] () bool { return watch(mut t, 'n', s) }
	assert a.check_dirty()
	a.dirty = false
	// versi belum terkorupsi short-circuit: watch pertama tetap true
	assert a.check_dirty()
	assert !a.check_dirty()
}
