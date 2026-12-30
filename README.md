# v-tui

Framework TUI untuk [V](https://vlang.org) — renderer sel modern
(layout flexbox-lite + state reaktif ringan) di atas primitif `term.ui`
stdlib. Beda aliran dari MVU-nya termkit/bobatea komunitas: v-tui
deklaratif-reaktif. Lisensi MIT. Status: **0.3.0-dev** di `main` (0.2.0
adalah rilis terbaru) — renderer, layout, widget, reaktif minimal, dan
App facade sudah jalan; API belum stabil (pre-1.0).

## Status milestone

- [x] **M0 — Scaffold**: repo + LICENSE MIT + README + `v.mod`; `v version`
  jalan di Termux; hello-world TUI menampilkan teks statis.
- [x] **M1 — Renderer**: CellBuffer + diff renderer (`vtui/cellbuffer.v`,
  test unit murni di `vtui/cellbuffer_test.v`).
- [x] **M2 — Layout**: flex-lite row/column/grow/padding/margin/justify/align
  (`vtui/layout.v` + test unit); contoh nested box di `main.v`.
- [x] **M3 — Widget dasar**: Box/Text(label)/Input/List/Progress + key
  handling (`vtui/widgets.v` + test); demo interaktif di `main.v`.
- [x] **M4 — Reaktif**: `Signal[T]` + `Tracker` (render-on-dirty);
  contoh counter interaktif di `main.v` (`vtui/reactive.v` + test).
- [x] **M5 — Pola rilis**: CHANGELOG + `examples/` + README jujur soal
  status + tag `v0.1.0` + GitHub release terbit lewat alur deployer.

Arsitektur berlapis: L0 primitif `term.ui` → L1 CellBuffer+diff →
L2 layout flex-lite → L3 Signal reaktif minimal → L4 widget MVP.
Seluruh panggilan gambar L0 terisolasi di `draw_changes`
(`vtui/cellbuffer.v`); lifecycle loop ada di `vtui/app.v`.

## Prasyarat (Termux/arm64)

Tidak ada paket `v` yang layak di Termux; build dari source:

```bash
pkg install clang libexecinfo libgc libgc-static tcc make git
git clone --depth=1 https://github.com/vlang/v /root/v-src
cd /root/v-src && make        # VJOBS=1 bila RAM mepet
./v symlink
v version
```

Di mesin proot-root, `pkg` menolak root — padanannya
`apt-get install -y tcc libgc-dev git` (clang/make/libc sudah ada).
Di lingkungan itu V hasil build tidak membawa `libgc.a` bundled,
jadi build hello-world butuh flag eksplisit:

```bash
v -cc clang -d use_bundled_libgc -o hello .
```

## Menjalankan

Demo interaktif utama di root repo (Input/List/Progress/Counter):

```bash
cd /root/v-tui
v run .        # atau build: v -o v_tui . && ./v_tui
```

Contoh terpisah di `examples/`:

```bash
v -o hello examples/hello && ./hello          # teks statis via buffer
v -o counter examples/counter && ./counter    # Signal + Tracker
```

Di mesin proot tambahkan flag `-cc clang -d use_bundled_libgc`
(lihat bagian Prasyarat). Keluar dengan `q` atau `Esc` tergantung
contoh.

## App facade

Loop aplikasi (layout → paint → diff → flush, resize = repaint penuh)
tinggal di library. Sediakan scene builder, lalu opsional hook:

```v
mut st := &MyState{count: vtui.signal(0), tracker: vtui.new_tracker()}
mut app := vtui.new_app(fn [st] () vtui.Node { return build_scene(st) })
app.on_key = fn [mut st] (e &tui.Event) bool {
	// true = tertangani + minta redraw; false = default App (Esc/q keluar)
	return my_key_handler(mut st, e)
}
app.dirty_check = fn [st] () bool {
	return vtui.watch(mut st.tracker, 'count', &st.count)
}
app.run()!
```

Catatan V: closure menangkap nilai by-copy — tangkap **pointer** state
(`&MyState`) di daftar capture (`fn [st]`, `fn [mut st]`) agar mutasi
terlihat lintas callback. Lihat `examples/counter`.

## Status kejujuran

Proyek muda di atas V **pre-1.0**: API `term.ui` dan API v-tui sendiri
bisa berubah antar-versi; layout masih flex-lite (padding/margin
seragam, tanpa gap/wrap/absolute). Rune double-width (CJK/emoji) sudah
ditangani renderer; combining marks dilewati. Fokus saat ini
Unix/Termux.

## Test

```bash
v test ./vtui    # di mesin proot: v -cc clang -d use_bundled_libgc test ./vtui
```
