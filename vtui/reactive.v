module vtui

// Signal[T] is a reactive value: get/set, with a version that increments
// whenever the value changes. T must be comparable (==) — numbers,
// strings, bools, etc.
pub struct Signal[T] {
mut:
	value   T
	version u64
}

// signal creates a new Signal holding `initial` (version 0).
pub fn signal[T](initial T) Signal[T] {
	return Signal[T]{
		value: initial
	}
}

// get returns the current value.
pub fn (s &Signal[T]) get() T {
	return s.value
}

// set writes a new value; it returns true and increments the version
// only when the value actually changes.
pub fn (mut s Signal[T]) set(new_value T) bool {
	if new_value == s.value {
		return false
	}
	s.value = new_value
	s.version++
	return true
}

// update applies f to the current value (same semantics as set).
pub fn (mut s Signal[T]) update(f fn (T) T) T {
	s.set(f(s.value))
	return s.value
}

// version returns the signal version (increments on every value change).
pub fn (s &Signal[T]) version() u64 {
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
