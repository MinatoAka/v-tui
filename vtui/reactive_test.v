module vtui

fn test_signal_get_set_and_version() {
	mut s := signal(41)
	assert s.get() == 41
	assert s.version() == 0
	assert s.set(42)
	assert s.get() == 42
	assert s.version() == 1
}

fn test_signal_set_same_value_is_noop() {
	mut s := signal(7)
	assert !s.set(7)
	assert s.version() == 0
	assert s.set(8)
	assert !s.set(8)
	assert s.version() == 1
}

fn test_signal_update() {
	mut s := signal(1)
	assert s.update(fn (v int) int { return v + 1 }) == 2
	assert s.get() == 2
	assert s.version() == 1
	// an update that yields the same value does not bump the version
	assert s.update(fn (v int) int { return v }) == 2
	assert s.version() == 1
}

fn test_signal_of_string() {
	mut s := signal('halo')
	assert s.get() == 'halo'
	assert s.set('dunia')
	assert s.get() == 'dunia'
	assert !s.set('dunia')
}

fn test_tracker_first_watch_true_then_false() {
	s := signal(0)
	mut t := new_tracker()
	assert watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
}

fn test_tracker_detects_change_once() {
	mut s := signal(0)
	mut t := new_tracker()
	assert watch(mut t, 'a', s)
	s.set(1)
	assert watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
	s.set(2)
	s.set(3)
	assert watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
}

fn test_tracker_signals_are_independent() {
	mut a := signal(0)
	mut b := signal('x')
	mut t := new_tracker()
	assert watch(mut t, 'a', a)
	assert watch(mut t, 'b', b)
	a.set(1)
	assert watch(mut t, 'a', a)
	assert !watch(mut t, 'b', b)
	b.set('y')
	assert !watch(mut t, 'a', a)
	assert watch(mut t, 'b', b)
}

fn test_tracker_invalidate_all() {
	s := signal(0)
	mut t := new_tracker()
	assert watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
	t.invalidate_all()
	assert watch(mut t, 'a', s)
	assert !watch(mut t, 'a', s)
}
