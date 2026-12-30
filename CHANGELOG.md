# Changelog

Semua perubahan penting v-tui dicatat di sini. Versi mengikuti milestone
blueprint. Status: proyek muda di atas V pre-1.0 — API belum stabil dan
bisa berubah antar-versi.

## [Unreleased]

- Renderer: dukungan rune double-width (CJK/emoji) — `rune_width`, sel
  lanjutan `Cell.cont`, pemeliharaan pasangan saat menimpa, lebar intrinsik
  teks berbasis kolom. Combining marks dilewati.
- CI: smoke test runtime demo lewat tmux (capture layar, kirim Tab/+/Esc,
  pastikan teks berubah) selain unit test dan build.

## [0.2.0] - 2026-12-30

- App facade (`vtui/app.v`): `new_app(scene)`, hook `on_key`/`dirty_check`,
  `run()` — event loop + layout + paint + diff kini di library; demo root
  dan `examples/counter` memakainya. `paint_node` naik ke `vtui/widgets.v`.
- CI: workflow GitHub Actions (build V dari source, test `vtui`, build
  demo + examples) hijau.

## [0.1.0] - 2026-12-30

Rilis pertama. Tag v0.1.0 dan GitHub release diterbitkan lewat alur
deployer (repo: MinatoAka/v-tui).

- **M0 — Scaffold**: LICENSE MIT, README, `v.mod`; toolchain V 0.5.3
  terverifikasi di Termux (`v version`).
- **M1 — Renderer**: `vtui.CellBuffer` + diff renderer dengan run-grouping
  dan repaint penuh saat resize.
- **M2 — Layout**: flex-lite — row/column, grow, padding, margin, ukuran
  eksplisit, justify/align.
- **M3 — Widget**: Box, Text/label, Input (satu baris + kursor),
  List (navigasi ↑↓/j/k), Progress; state widget murni dengan key handling.
- **M4 — Reaktif**: `Signal[T]` (get/set/version) + `Tracker`
  render-on-dirty; contoh counter interaktif.
- **Contoh**: `examples/hello` (teks statis via buffer) dan
  `examples/counter` (Signal + Tracker).

### Catatan perbaikan selama pengembangan

- Koordinat `term.ui` bersifat 1-based (CUP mentah); adapter renderer
  mengonversi koordinat 0-based buffer dengan `+1` (lihat
  `draw_changes`).
