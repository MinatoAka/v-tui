<div align="center">

<img src="docs/assets/banner.svg" alt="v-tui" width="760">

**The declarative-reactive TUI framework for [V](https://vlang.org)**

_cell-buffer diff renderer · flex-lite layout · widgets · signals · keyboard & mouse_

<p>
  <a href="https://github.com/MinatoAka/v-tui/actions/workflows/ci.yml"><img src="https://github.com/MinatoAka/v-tui/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/MinatoAka/v-tui" alt="License: MIT"></a>
  <a href="https://github.com/MinatoAka/v-tui/releases"><img src="https://img.shields.io/github/v/release/MinatoAka/v-tui" alt="Version"></a>
  <a href="https://vlang.org"><img src="https://img.shields.io/badge/language-V-5d87bf" alt="Language: V"></a>
  <img src="https://img.shields.io/badge/platform-Linux%20%7C%20Windows%20%7C%20Termux-lightgrey" alt="Platform">
  <a href="https://saweria.co/AKaAturDompet"><img src="https://img.shields.io/badge/Support-Saweria-orange" alt="Support via Saweria"></a>
</p>

</div>

**A declarative-reactive TUI framework for [V](https://vlang.org).**
v-tui layers a modern cell renderer on top of the stdlib `term.ui`
primitives: you describe the interface as a tree of nodes, and the
library handles layout, painting, and minimal diffs to the terminal —
only changed cells are written each frame.

MIT licensed · **Status: 1.6.0** (latest release) · Linux/Termux,
Windows verified in CI (see Platform support) ·
Stable API frozen by semver (V itself pre-1.0)

## Features

- **Renderer** — double-buffered cell diffing with run-grouping,
  full repaint on resize, grapheme-aware text: correct widths for
  CJK, emoji (ZWJ sequences, skin tones, flags), and combining
  marks, plus styled text spans and alignment.
- **Layout** — flex-lite: row/column, `grow`, `gap`, explicit sizes,
  per-side padding/margin, justify/align, multi-line **wrap**, and
  **absolute** positioning.
- **Widgets** — Box, Text/label, single-line Input (cursor editing,
  viewport scrolling), List (scrolling window, keyboard + mouse),
  Progress/Slider bar (draggable), word-wrapping text, focus rings.
- **Reactive** — `Signal[T]` with version tracking and a `Tracker`
  for render-on-dirty frames; no scheduler, effects land on the next
  frame callback.
- **App facade** — `new_app(scene)` + `on_key` / `on_mouse` /
  `on_resize` / `dirty_check` hooks + blocking `run()`, with
  `hit_test` picking over the last laid-out tree.
- **Proven in CI** — unit tests, a tmux runtime smoke test, and a
  generated-docs drift check on every push; the frame pipeline
  benchmarks at ~17k fps (80×24) on modest hardware.

## Quick start

Build V from source first (no usable `v` package on Termux; see
[vlang.org/install](https://vlang.org/install)), then:

```bash
v run .                                     # interactive demo
v -o hello examples/hello && ./hello        # static-text example
v -o counter examples/counter && ./counter  # Signal + Tracker example
v -prod -o bench examples/bench && ./bench  # frame-pipeline benchmark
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
the main demo; mouse click/wheel/drag work wherever widgets support
them).

## Usage

```v
import term.ui as tui
import v_tui.vtui

struct St {
mut:
	count   vtui.Signal[int]
	tracker vtui.Tracker
}

fn build(st &St) vtui.Node {
	return vtui.box(vtui.Layout{
		direction: .column
		padding:   1
		gap:       1
	}, tui.Color{r: 63, g: 81, b: 181}, [
		vtui.text_node('Counter'),
		vtui.text_node('count = ${st.count.get()}'),
		vtui.text_node('press + or Up'),
	])
}

fn main() {
	mut st := &St{count: vtui.signal(0), tracker: vtui.new_tracker()}
	mut app := vtui.new_app(fn [st] () vtui.Node { return build(st) })
	app.on_key = fn [mut st] (e &tui.Event) bool {
		if e.code == .up || e.code == .plus {
			st.count.set(st.count.get() + 1)
		}
		return false // false: App default (Esc/q) + dirty via Signal
	}
	app.dirty_check = fn [st] () bool {
		return vtui.watch(mut st.tracker, 'count', &st.count)
	}
	app.run()!
}
```

Note the capture lists (`fn [st]`, `fn [mut st]`): V closures capture
by copy, so callbacks capture a **pointer** to your state struct —
see `examples/counter` for the full working version.

## Using as a dependency

```bash
v install --git https://github.com/MinatoAka/v-tui
```

This installs the `v_tui` module; the library itself is its `vtui`
submodule, imported as `import v_tui.vtui` (verified end-to-end from
an external project).

## Real-world example

- **[VOCaS](https://github.com/MinatoAka/VOCaS)** — *Vlang Open
  Crypto and Stock*: a full crypto/stock terminal (Indodax + Yahoo
  Finance data, SMA/EMA/cross, weekly S&R, monthly seasonality)
  rewritten from the Go project
  [NewChronos](https://github.com/MinatoAka/NewChronos) in V on top
  of v-tui. It is the framework's living integration test: App
  facade with focus ring and text selection, themed multi-series
  chart + sparkline, tabs, command palette, toast, and async
  refresh via `Task` — with its numbers verified live against the
  Go oracle.

## Documentation

- [docs/api.md](docs/api.md) — API reference, **generated** from the
  doc comments by `docs/generate_docs.v`; CI fails when it drifts.
  Do not edit it by hand — edit the comments in `vtui/*.v` instead.
- `v doc ./vtui` — the same doc comments, rendered locally.
- [CHANGELOG.md](CHANGELOG.md) — release history.

## API stability

The public surface is defined explicitly in
[docs/api.md](docs/api.md): **Stable API** (App + callback types,
widgets and widget state, Theme, Node/Layout scene construction,
hit-test/focus queries, reactive primitives) vs **Low-level API**
(CellBuffer/diff/draw plumbing, layout measurement, paint helpers
for custom renderers). Breaking changes to the Stable surface are
called out in the CHANGELOG (and, after 1.0, restricted to major
releases); the docs generator fails CI if a new public declaration
has no tier, so the split cannot drift. Since 1.0 the renderer
plumbing lives in the `v_tui.vtui.lowlevel` submodule
(`vtui.Cell`/`vtui.CellBuffer` remain as type aliases);
Node-dependent paint/measurement helpers stay in `vtui` as
Low-level by tier.

## Architecture

| Layer | Contents |
|-------|----------|
| L0 | `term.ui` primitives — drawing calls isolated in `draw_changes` |
| L1 | `CellBuffer` + diff renderer, grapheme-aware cells |
| L2 | Flex-lite layout: row/column, grow, gap, wrap, absolute |
| L3 | `Signal[T]` + `Tracker` (render-on-dirty) |
| L4 | Widgets: Box, Text, Input, List, Progress |

The App facade ties it together: layout → paint → diff → flush,
repainting fully on resize.

## Platform support

v-tui deliberately focuses on **Linux / Termux** — the maintainer's
daily environment, where the demo and examples are exercised daily
and in CI (unit tests, tmux runtime smoke, screenshots).

- **Windows** — best-effort only. It cross-compiles in CI and the
  unit tests pass natively on `windows-latest`, but the interactive
  runtime has not been exercised against a real Windows console
  (CI runners have no console to attach). v-tui has no
  platform-specific code — `term.ui` abstracts the terminal — so
  keeping Windows compiling costs a CI gate, not a fork. Bug reports
  from real Windows consoles are welcome.
- **macOS** — untested; expected to work via the same Unix `term.ui`
  path as Linux, but not claimed.

## License

MIT — see [LICENSE](LICENSE).
