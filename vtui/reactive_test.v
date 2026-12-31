module vtui

import time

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

fn hammer_signal(s &Signal[int], n int) {
	for _ in 0 .. n {
		s.update(fn (v int) int { return v + 1 })
	}
}

fn test_signal_concurrent_updates_are_atomic() {
	mut s := signal(0)
	_ := s.version()
	for _ in 0 .. 4 {
		go hammer_signal(&s, 250)
	}
	// poll until all increments land (deadline-guarded)
	mut spins := 0
	for s.get() < 1000 && spins < 5000 {
		time.sleep(10 * time.millisecond)
		spins++
	}
	assert s.get() == 1000
	assert s.version() == 1000
}

fn slow_answer() int {
	time.sleep(200 * time.millisecond)
	return 42
}

fn test_task_poll_returns_result() {
	mut t := spawn_task(slow_answer)
	// still running right after spawn (200ms of work)
	mut poll_none := true
	if _ := t.poll() {
		poll_none = false
	}
	assert poll_none
	mut spins := 0
	for !t.is_done() && spins < 5000 {
		time.sleep(10 * time.millisecond)
		spins++
	}
	assert t.is_done()
	result := t.poll() or { panic('expected result') }
	assert result == 42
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
