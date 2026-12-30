module vtui

// Signal[T] adalah nilai reaktif: get/set, dengan version yang naik setiap
// nilai berubah. T harus comparable (==) — angka, string, bool, dsb.
pub struct Signal[T] {
mut:
	value   T
	version u64
}

// signal membuat Signal baru berisi initial (version 0).
pub fn signal[T](initial T) Signal[T] {
	return Signal[T]{
		value: initial
	}
}

// get mengembalikan nilai saat ini.
pub fn (s &Signal[T]) get() T {
	return s.value
}

// set menulis nilai baru; mengembalikan true dan menaikkan version hanya
// bila nilai benar-benar berubah.
pub fn (mut s Signal[T]) set(new_value T) bool {
	if new_value == s.value {
		return false
	}
	s.value = new_value
	s.version++
	return true
}

// update menerapkan f ke nilai saat ini (semantik sama dengan set).
pub fn (mut s Signal[T]) update(f fn (T) T) T {
	s.set(f(s.value))
	return s.value
}

// version mengembalikan versi sinyal (naik pada setiap perubahan nilai).
pub fn (s &Signal[T]) version() u64 {
	return s.version
}

// Tracker mencatat versi terakhir tiap sinyal yang di-watch berdasarkan nama.
// Pola pakai di frame callback: render ulang hanya bila watch mengembalikan
// true untuk minimal satu sinyal — tidak ada scheduler, efeknya terjadi
// pada pemeriksaan berikutnya.
pub struct Tracker {
mut:
	versions map[string]u64
}

// new_tracker membuat Tracker kosong (watch pertama selalu true).
pub fn new_tracker() Tracker {
	return Tracker{}
}

// watch memeriksa sinyal bernama name: true bila versinya berubah sejak
// pemeriksaan terakhir (atau belum pernah di-watch), lalu mencatat versinya.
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

// invalidate_all membuat watch berikutnya untuk semua nama kembali true
// (mis. setelah resize).
pub fn (mut t Tracker) invalidate_all() {
	t.versions = map[string]u64{}
}
