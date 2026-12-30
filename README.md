# v-tui

[![CI](https://github.com/MinatoAka/v-tui/actions/workflows/ci.yml/badge.svg)](https://github.com/MinatoAka/v-tui/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/github/license/MinatoAka/v-tui)](LICENSE)
[![Version](https://img.shields.io/github/v/release/MinatoAka/v-tui)](https://github.com/MinatoAka/v-tui/releases)
[![Language: V](https://img.shields.io/badge/language-V-5d87bf)](https://vlang.org)
![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20Termux-lightgrey)
[![Support via Saweria](https://img.shields.io/badge/Support-Saweria-orange)](https://saweria.co/AKaAturDompet)

A declarative-reactive TUI framework for [V](https://vlang.org), built
on the stdlib `term.ui` primitives: grapheme-aware cell-buffer diff
renderer (correct CJK/emoji widths), flex-lite layout,
Box/Text/Input/List/Progress widgets, `Signal` reactivity, and an
App facade (`new_app` + hooks + `run()`) with keyboard and mouse.

MIT licensed. **Status: 0.10.0-dev** on `main` (0.9.0 is the latest
release; blueprint milestones M0–M5 complete). The API is **not
stable yet** — v-tui sits on pre-1.0 V, and layout is still flex-lite.
Current focus: Unix/Termux.

## Quick start

Build V from source first (no usable `v` package on Termux; see
[vlang.org/install](https://vlang.org/install)), then:

```bash
v run .                                     # interactive demo
v -o hello examples/hello && ./hello        # static-text example
v -o counter examples/counter && ./counter  # Signal + Tracker example
v -prod -o bench examples/bench && ./bench    # frame-pipeline benchmark
v test ./vtui
```

On proot-root machines `pkg` refuses to run as root (use
`apt-get install -y tcc libgc-dev git` instead), and builds need
explicit flags because the locally built V has no bundled `libgc.a`:

```bash
v -cc clang -d use_bundled_libgc test ./vtui
v -cc clang -d use_bundled_libgc -o v_tui .
```

Exit with `q` or `Esc` depending on the example (Tab cycles focus in
the main demo).

## Using as a dependency

```bash
v install --git https://github.com/MinatoAka/v-tui
```

This installs the `v_tui` module; the library itself is its `vtui`
submodule, imported as:

```v
import v_tui.vtui
```

(verified end-to-end from an external project). See
`examples/counter` for a complete consumer program.

## Documentation

API details live in the doc comments — generate them with:

```bash
v doc ./vtui
```

The reference summary in [docs/api.md](docs/api.md) is generated from
those doc comments by `docs/generate_docs.v` (CI fails when it
drifts) — do not edit it by hand; edit the comments instead.

Start with `App` (`vtui/app.v`), then `CellBuffer`/`diff_cells`
(`vtui/cellbuffer.v`), `Node`/`Layout` (`vtui/layout.v`), the widgets
(`vtui/widgets.v`), and `Signal`/`Tracker` (`vtui/reactive.v`).
Runnable usage: `examples/hello` (raw buffer) and `examples/counter`
(App facade). Changes are recorded in [CHANGELOG.md](CHANGELOG.md).

## Architecture

L0 `term.ui` primitives (all drawing calls isolated in
`draw_changes`) → L1 CellBuffer + diff renderer → L2 flex-lite layout
→ L3 reactive Signal → L4 widgets, driven by the App facade loop
(layout → paint → diff → flush; resize = full repaint).
