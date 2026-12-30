# Changelog

Semua perubahan penting v-tui dicatat di sini. Versi mengikuti milestone
blueprint. Status: proyek muda di atas V pre-1.0 — API belum stabil dan
bisa berubah antar-versi.

## [0.1.0] - 2026-12-30

Rilis lokal pertama. Repo belum di-push ke GitHub; tag dan publish
menyusul lewat alur rilis deployer.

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
