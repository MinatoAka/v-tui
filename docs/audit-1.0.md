# Audit kriteria 1.0 — v-tui (langkah 2)

> Metode: audit statis terarah terhadap `docs/1.0-criteria.md`
> (disahkan, commit `85dc97e`) pada baseline v0.15.8 (`f23d193`) plus
> bukti CI run `52932573928`. Scanner reviewer dilaporkan apa adanya:
> `reviewer.code`/`reviewer.security` mengembalikan
> `files_scanned: 0` untuk sumber `.v` — "0 findings" dari mereka
> **bukan** bukti bersih; audit ini manual (grep + baca jalur kode).
> Tanggal: 2026-12-31. Fase perbaikan disahkan pemilik ("gas") dan
> dikerjakan pada commit `b47a7b7`; status per-temuan di bagian
> "Status perbaikan" di bawah.

Baseline A1 (fingerprint judul Stable, terurut, sha256):
`f70e0f27129ffd83fc5597d5bebf3402cd471a4ee506a2aeb0621cdb1187250c`
(117 judul, diambil dari `docs/api.md` per-tier pada 0.15.8).

## Blocker 1.0

### BLK-1 — B1: klaim thread-safety `Signal`/`Task` belum terbukti race detector
- Bukti: tidak ada workflow race di `.github/` (grep `race` kosong);
  `deployer.ci_race` gagal dua kali dengan error skema
  non-JSON (bug tool dicatat ke memory global:
  `deployer-ci-race-nonjson-no-workflow`). Bukti yang ada saat ini
  hanya unit test lokal (`reactive_test.v`: hammer 4 thread × 250
  `update` = tepat 1000) — itu bukti atomisitas pada kasus uji
  tersebut, bukan bukti race detector.
- Analisis desain (statis): `Task` menulis `result_val`/`has_result`
  lalu `done.set(true)` di bawah mutex `Signal`; `poll()` membaca
  setelah `done.get()` memperoleh mutex yang sama — ada edge
  happens-before lewat unlock→lock. Desainnya masuk akal, tetapi
  **belum terverifikasi** oleh race detector.
- Perbaikan yang disyaratkan kriteria B1: buat workflow race CI
  (GitHub Actions, bukan lokal di Termux/ARM), jalankan suite `vtui`
  di bawahnya, catat run ID. Sampai itu hijau, B1 **tidak lulus**.

## Lulus (dengan bukti terbatas pada cakupan buktinya)

### B2 — Tidak ada `panic` eksplisit di kode produksi; permukaan implisit ter-guard
- `rg "panic\(" vtui --glob '!*_test.v'` → kosong (exit 1). Semua
  `panic(` ada di `*_test.v`.
- Buffer: dimensi negatif → 0 (`cellbuffer.v:43-44`); `get_cell`
  bounds-checked (`:60-64`); test negatif (`cellbuffer_test.v:19`)
  dan clipping ada.
- Pembagian berisiko ter-guard: slider `max<=min`/`step>0`
  (`widgets.v:67,90`), `scrollbar_geometry` `view_h<=0` (`:1531`),
  drag scrollbar (`:1505`), layout shrink/grow
  (`layout.v:613,660`), wrap `width<=0` (`content.v:251`,
  `widgets.v:1589`), markdown width 0 teruji
  (`content_test.v:65,75,87,109,124`).
- Batas klaim: ini bukti statis + suite hijau di CI `52932573928`
  (206 fungsi test). Bukan bukti untuk semua input.

### B3 — Error jalur utama tidak ditelan
- `App.run()` mempropagasikan: `a.tui_ctx.run()!` (`app.v:324`).
- Semua `or {}` di produksi adalah default hook tak-terpasang yang
  disengaja (`app.v:147-172`) atau none pada `find_by_id`
  (`widgets.v:898,1322`) — tidak ditemukan `or {}` kosong penelan
  error I/O. Panggilan gambar `term.ui` memang void di API-nya.

### B4 — Edge case teks/layout tercakup test yang ada
- Inventaris: 206 fungsi `test_*` (widgets 87, layout 55,
  cellbuffer 29, app 15, reactive 10, content 10). Mencakup:
  combining cluster di Input, rune lebar saat wrap, step nol slider,
  list kosong, seleksi kosong, wrap teks kosong, diff mismatch.
- C1/C2 (bukti CI 0.15.8): unit test Linux + Windows native,
  cross-compile Windows, tmux smoke — hijau di run `52932573928`.
  Klaim platform tetap sesuai kriteria C (Windows runtime untested).

## Backlog (tidak menghalangi 1.0, dicatat eksplisit)

- **BK-1** Test pengunci invariant: `diff_cells` pada pasangan
  lebar-0 (`cellbuffer.v:309` hanya aman karena invariant
  `cells.len == width*height`); `layout_root` dimensi 0/negatif;
  `scrollbar_geometry(0, 0, 0)`. Guard terverifikasi statis, test
  runtime belum ada.
- **BK-2** `content.v:288-289` memanggil `line_spans.last()` setelah
  `push_span` yang early-return untuk teks kosong — aman selama
  grapheme hasil split tidak pernah kosong; invariant ini belum
  dikunci test/defensive guard.
- **BK-3** Hazard salinan `Task[T]` by-value: API mengembalikan
  `&Task[T]` dan dokumentasi `Signal` sudah mewajibkan share-by-
  reference, tetapi doc `Task` belum menyebut larangan menyalin
  struct; salinan akan membagi mutex `done` tetapi menyalin snapshot
  `result_val`.
- **BK-4** Pembagian float `layout.aspect_ratio == 0.0` menghasilkan
  Inf→int di `layout.v:301,526,764` (bukan panic, tapi nilai tak
  terdefinisi secara praktis); belum ada guard/test.
- **BK-5** Scanner reviewer tidak menjangkau `.v` (`files_scanned: 0`)
  pada saat audit ini ditulis — **sudah RESOLVED** (lihat bagian
  Status perbaikan). Dicatat ke memory global
  (`reviewer-scanners-ignore-v-files`, kini berstatus RESOLVED).

## Status perbaikan (2026-12-31, commit `b47a7b7`)

- **BLK-1 — teratasi dengan bukti CI.** Workflow
  `.github/workflows/race.yml` dibuat (`v -race -cc clang test
  ./vtui`; TSan tanpa GC sesuai `driver/race.v` V). Run
  `52935636779` sukses 4m16s; CI normal untuk commit yang sama
  (`52935605196`) juga sukses. Batas klaim: B1 terbukti hanya untuk
  kasus yang dijalankan suite pada run itu. Catatan tool:
  `deployer.ci_race` tetap error skema non-JSON walau workflow
  sudah ada — dispatch dilakukan via `gh workflow run` (bug
  diperbarui di memory global).
- **BK-1 — selesai.** Test pengunci ditambahkan:
  `test_diff_zero_size_buffers_is_empty` (cellbuffer),
  `test_layout_root_zero_and_negative_size` (layout — juga
  mengunci semantik overflow anak non-shrinkable),
  `test_scrollbar_geometry_zero_view_is_zero` (widgets).
- **BK-2 — selesai.** `content.v` kini meng-guard set bg dengan
  `cells[k].len > 0` sebelum `line_spans.last()`.
- **BK-3 — selesai.** Doc `Task[T]` di `reactive.v` kini melarang
  copy by-value secara eksplisit; `docs/api.md` diregenerasi.
- **BK-4 — koreksi atas laporan audit ini.** Ketiga situs
  pembagian ternyata **sudah** ter-guard `aspect_ratio > 0`
  (`layout.v:299,522,760`) — klaim "belum ada guard" di atas
  keliru. Ditutup dengan test pengunci
  `test_aspect_ratio_zero_is_ignored`.
- **BK-5 — RESOLVED di luar repo ini** (reviewer v0.23.4, commit
  `9b9f94d` per memory global; tidak termasuk commit `b47a7b7`).
  Akar masalahnya: daftar ekstensi `CODE_EXTS` milik scanner belum
  memuat `.v`, sehingga semua file V tersaring keluar sebelum
  aturan berjalan. Diverifikasi ulang 2026-12-31 dari sesi ini:
  `reviewer.code` dan `reviewer.security` atas `vtui/` melaporkan
  `files_scanned: 14`, `findings: 0` — scanner kini benar-benar
  membaca file V (findings 0 tetap bukan bukti bersih mutlak).

## Belum dikerjakan (bukan temuan — memang di luar langkah 2)

- A2/A3 split submodul fisik + breaking note: pekerjaan 1.0 itu
  sendiri, setelah blocker beres dan Stable freeze dimulai.
- D3 instalasi eksternal diulang pada kandidat 1.0.
- E1–E3 bukti rilis per run ID kandidat 1.0.
