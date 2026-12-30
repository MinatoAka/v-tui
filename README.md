# v-tui

Framework TUI untuk [V](https://vlang.org) — renderer sel modern
(layout flexbox-lite + state reaktif ringan) di atas primitif `term.ui`
stdlib. Beda aliran dari MVU-nya termkit/bobatea komunitas: v-tui
deklaratif-reaktif. Lisensi MIT. Status: **M0 scaffold** (pre-1.0).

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
- [ ] **M5 — Pola rilis**: CHANGELOG, `examples/`, tag `v0.1.0`.

Arsitektur berlapis: L0 primitif `term.ui` → L1 CellBuffer+diff →
L2 layout flex-lite → L3 Signal reaktif minimal → L4 widget MVP.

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

## Menjalankan hello-world (M0)

```bash
cd /root/v-tui
v run .        # atau: v . -o hello && ./hello
```

Teks statis tampil di layar; tekan `q` atau `Esc` untuk keluar.

## Test

```bash
v test ./vtui    # di mesin proot: v -cc clang -d use_bundled_libgc test ./vtui
```
