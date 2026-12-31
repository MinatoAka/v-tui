module vtui

import sync

// Signal[T] is a reactive value: get/set, with a version that increments
// whenever the value changes. T must be comparable (==) — numbers,
// strings, bools, etc. Signals are safe to update from worker threads
// (all access is mutex-guarded when the signal was created via
// signal()); share them by reference (&Signal[T]) rather than copying.
pub struct Signal[T] {
mut:
	mu      &sync.Mutex
	value   T
	version u64
}

fn (mut s Signal[T]) lock() {
	if s.mu != unsafe { nil } {
		s.mu.lock()
	}
}

fn (mut s Signal[T]) unlock() {
	if s.mu != unsafe { nil } {
		s.mu.unlock()
	}
}

// signal creates a new Signal holding `initial` (version 0).
pub fn signal[T](initial T) Signal[T] {
	return Signal[T]{
		mu:    sync.new_mutex()
		value: initial
	}
}

// get returns the current value.
pub fn (mut s Signal[T]) get() T {
	s.lock()
	defer {
		s.unlock()
	}
	return s.value
}

// set writes a new value; it returns true and increments the version
// only when the value actually changes.
pub fn (mut s Signal[T]) set(new_value T) bool {
	s.lock()
	defer {
		s.unlock()
	}
	if new_value == s.value {
		return false
	}
	s.value = new_value
	s.version++
	return true
}

// update atomically applies f to the current value (same change
// semantics as set) and returns the new value. f runs under the lock
// and must not access this signal.
pub fn (mut s Signal[T]) update(f fn (T) T) T {
	s.lock()
	defer {
		s.unlock()
	}
	nv := f(s.value)
	if nv != s.value {
		s.value = nv
		s.version++
	}
	return s.value
}

// version returns the signal version (increments on every value change).
pub fn (mut s Signal[T]) version() u64 {
	s.lock()
	defer {
		s.unlock()
	}
	return s.version
}

// Tracker records the last-seen version of each watched signal, by name.
// Usage pattern in a frame callback: re-render only when watch returns
// true for at least one signal — there is no scheduler; the effect
// happens on the next check.
pub struct Tracker {
mut:
	versions map[string]u64
}

// new_tracker creates an empty Tracker (the first watch always returns true).
pub fn new_tracker() Tracker {
	return Tracker{}
}

// watch checks the signal named `name`: true when its version changed
// since the last check (or it was never watched), then records the version.
pub fn watch[T](mut t Tracker, name string, s &Signal[T]) bool {
	ver := s.version()
	if name !in t.versions {
		t.versions[name] = ver
		return true
	}
	if t.versions[name] != ver {
		t.versions[name] = ver
		return true
	}
	return false
}

// invalidate_all makes the next watch for every name return true again
// (e.g. after a resize).
pub fn (mut t Tracker) invalidate_all() {
	t.versions = map[string]u64{}
}

// Task[T] is a one-shot background computation spawned with
// spawn_task. The worker runs `work` on its own thread, stores the
// result, then flips `done`; the UI thread polls is_done()/poll()
// (typically from a DirtyFn or TickFn) and reads the result once the
// done signal flips — the mutex-guarded set/get pair on `done`
// provides the happens-before edge for `result_val`. Share tasks by
// reference (&Task[T], as spawn_task returns); copying a Task by
// value copies the result_val/has_result snapshot while sharing the
// done mutex, which breaks that story — do not copy.
pub struct Task[T] {
mut:
	result_val T
	has_result bool
	done       Signal[bool]
}

// spawn_task starts `work` on a new thread and returns the task handle.
pub fn spawn_task[T](work fn () T) &Task[T] {
	mut t := &Task[T]{
		done: signal(false)
	}
	go t.run_task(work)
	return t
}

fn (mut t Task[T]) run_task(work fn () T) {
	t.result_val = work()
	t.has_result = true
	t.done.set(true)
}

// is_done reports whether the worker has finished.
pub fn (t &Task[T]) is_done() bool {
	return t.done.get()
}

// poll returns the result once done, or none while still running (or
// if the worker somehow finished without a result).
pub fn (mut t Task[T]) poll() ?T {
	if t.done.get() && t.has_result {
		return t.result_val
	}
	return none
}
