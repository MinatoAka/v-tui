# Changelog

All notable changes to v-tui are recorded here. Versions follow the
blueprint milestones. Status: a young project on top of pre-1.0 V —
since 1.0.0 the Stable API is frozen by semantic versioning;
Low-level API may change at any time.

## [Unreleased]

_(nothing yet)_

## [1.6.0] - 2027-01-02

New APIs (Stable additions, backward compatible):

- **Colorizer**: `colorize_node` wraps any node with fg/bg
  colors; `colorize_auto` picks the foreground automatically
  for contrast against the background (`contrast_fg`, WCAG
  luminance ratio); `colorize_theme` applies a `Theme`'s
  fg/bg. This replaces hand-rolled brightness math in apps
  when accent colors are light.
- **Styled wrapping**: `wrapped_spans_node` word-wraps mixed
  styled spans to a width while preserving each span's
  fg/bg/attrs/link across line breaks (plain `wrapped_text_node`
  remains for single-style text).
- **Frame snapshots**: `snapshot_text` / `snapshot_ansi` render
  a painted `CellBuffer` to plain text / ANSI-colored text —
  the machine-checkable photograph of a frame, so display
  tests at several terminal sizes can be automated instead of
  eyeballed via tmux captures.

## [1.5.1] - 2027-01-02

- Focus ring fix: `paint_ring` now draws the border one cell
  **outside** the node's rect instead of on its boundary, so
  one-row focusable nodes (e.g. tab strips) keep their labels
  visible instead of having them overwritten by the border.

## [1.5.0] - 2027-01-02

New widgets (Stable API additions, backward compatible):

- **Multi-series chart**: `ChartSeries` + `chart_multi_node`/
  `chart_multi_node_t` — several series over one shared range
  with per-series colors, braille lines and/or ● dots, plus a
  legend row. This closes the gap to full chart UIs (close +
  EMA overlays) that single-series `chart_node` could not draw.
- **Donut gauge**: `donut_node`/`donut_node_t` — braille ring
  filled clockwise from the top to `ratio`, dim remainder.

Generated docs verified in sync (208 Stable declarations).

## [1.4.0] - 2026-12-31

New widgets (Stable API additions, backward compatible):

- **Command Palette**: filterable command list over an embedded
  input (`CommandPaletteState`, `command_palette_node`/
  `command_palette_node_t`) — type to filter, arrows to highlight,
  Enter to choose, Esc to cancel.
- **BarChart**: vertical block bar chart (`bar_chart_node`/
  `bar_chart_node_t`) completing the chart family.
- **Interactive Table**: selectable, scrolling `TableState`
  (`new_table`, `table_state_node`/`table_state_node_t`) with
  themed header and accent selection row.
- **Help bar**: one-row keymap legend (`help_node`/
  `help_node_t`).
- **LogViewer**: append-only scrolling log (`LogViewerState`,
  `log_viewer_node`/`log_viewer_node_t`) with follow-the-tail
  mode and keyboard scrolling.

The demo shows the palette (press P) and the bar chart.

## [1.3.0] - 2026-12-31

New widgets (Stable API additions, backward compatible):

- **Canvas**: generic braille dot canvas (`Canvas`, `new_canvas`,
  `set_pixel`, `line`, `rect`, `clear`, `canvas_node`/
  `canvas_node_t`) for custom plots and shapes.
- **Select**: dropdown state widget (`SelectState`, `new_select`,
  `select_node`/`select_node_t`) — collapsed header with cycling,
  expanded option list with highlight, Enter/Space to open or
  confirm, Esc to cancel; focusable and themed.

The demo shows both: a canvas wave under the chart and a working
select dropdown in the Counter tab.

## [1.2.0] - 2026-12-31

New widgets (Stable API additions, backward compatible):

- **Modal/Dialog**: bordered themed dialog box (`dialog_node`/
  `dialog_node_t`) and `ModalState` with eased reveal animation
  driven from `on_tick` (`modal_node`/`modal_node_t`), focusable
  for the focus ring.
- **Toast**: transient notification (`ToastState`, `toast_node`/
  `toast_node_t`) with tick-based lifetime and eased fade-out.

The demo shows both: press M for the modal dialog and T for a
toast (when the textarea is not focused).

## [1.1.0] - 2026-12-31

New widgets (Stable API additions, backward compatible):

- **Chart**: braille line chart (`chart_node`/`chart_node_t`),
  one-row `sparkline_node`/`sparkline_node_t`, and `ChartState`
  with eased reveal animation driven from `on_tick`
  (`chart_state_node`/`chart_state_node_t`). All themed.
- **Gauge**: labeled themed gauge with percentage readout
  (`gauge_node`/`gauge_node_t`).
- **Checkbox** and **RadioGroup** state widgets with keyboard
  handling, focusable nodes, and themed variants.

The demo shows the animated chart, sparkline, and gauge.

## [1.0.0] - 2026-12-31

First stable release. The Stable API surface (117 declarations)
is frozen: breaking changes only in major releases. Low-level API
may change anytime.

### Breaking (Low-level only)

- Renderer plumbing moved to the `v_tui.vtui.lowlevel` submodule:
  `Cell`, `CellBuffer`, `blank_cell`, `new_cell_buffer`, cell
  get/set, `Change`, `diff_cells`, `DrawRun`, `plan_runs`,
  `draw_changes` (`examples/hello` updated to match).
  `vtui.Cell`/`vtui.CellBuffer` remain as type aliases, and
  `rune_width`/`split_graphemes`/`grapheme_width` remain Stable
  wrappers delegating to the submodule.
- Node-dependent Low-level helpers (paint/measurement) stay in
  `vtui` — they take `Node`/state types, so they cannot move
  without a module cycle — but remain Low-level by tier.

## [0.15.9] - 2026-12-31

- Race detector in CI: new `.github/workflows/race.yml` runs
  `v -race -cc clang test ./vtui` (ThreadSanitizer, no GC) on every
  push/PR — green TSan runs in CI, so the thread-safety claim for
  `Signal`/`Task` is verified by the race detector, not only by
  unit tests.
- Audit backlog fixes (BK-1..BK-4):
  invariant-locking tests for zero-size diff/layout/scrollbar,
  an empty-grapheme guard before `last()` in Markdown wrap
  background carry, an explicit do-not-copy note for `Task[T]`,
  and a locking test that `aspect_ratio == 0.0` is ignored (the
  guards already existed).

## [0.15.8] - 2026-12-31

- API surface tiers: every public declaration is now classified
  Stable vs Low-level in `docs/generate_docs.v`, and `docs/api.md`
  is split into Stable/Low-level sections with an explicit
  definition of the public surface. The generator exits non-zero
  (naming the offender) on unclassified or stale classifications,
  so new API cannot land without a tier decision. Also fixed
  single-line `pub const` parsing in the generator —
  `sizing_max_content` and `TextAlign` are now documented.

## [0.15.7] - 2026-12-31

- Async primitives: `Signal` is now thread-safe (mutex-guarded
  get/set/update/version; share by reference), and `Task[T]` runs a
  computation on a worker thread — `spawn_task(work)`, poll with
  `is_done()`/`poll()` from a `DirtyFn`/`TickFn`, read the result
  once done.

## [0.15.6] - 2026-12-31

- Text selection: `SelectionState` (mouse down/drag/up tracking,
  normalized rect, `text()` extraction from a painted buffer),
  wired into App via opt-in `text_select` with inverse highlighting
  of the selected cells during paint.
- Hyperlinks: OSC 8 links end-to-end — `Cell.link`/`Span.link`,
  run grouping by link, open/close sequences in `draw_changes`,
  `[text](url)` parsing in Markdown. Fixed a wrap-regrouping bug
  that dropped links when spans were re-split to lines.

## [0.15.5] - 2026-12-31

- Animation clock: `App.on_tick(elapsed_ms, delta_ms)` runs every
  frame (returning true marks dirty), `App.elapsed_ms` accumulates,
  and cubic easing helpers (`ease_linear`, `ease_in_cubic`,
  `ease_out_cubic`, `ease_in_out_cubic`) are provided. The demo
  spinner now advances from the tick instead of a frame counter.

## [0.15.4] - 2026-12-31

- App-integrated focus: `App.auto_focus` consumes Tab/Shift-Tab
  before `on_key` and cycles `App.focus` over the last laid-out
  tree; `App.focus_ring` paints the focus border around the focused
  node each frame (via the new public `paint_ring`). The demo now
  runs on this instead of hand-rolled focus tracking.

## [0.15.3] - 2026-12-31

- Centralized theming: `Theme` palette (`vtui/theme.v`) with
  `default_theme()`/`light_theme()`, consumed via themed widget
  variants (`list_node_t`, `list_node_window_t`, `tabs_node_t`)
  instead of hardcoded indigo/gray constants. Plain variants keep
  byte-identical default rendering.

## [0.15.2] - 2026-12-31

- Content rendering: syntax-highlighted code blocks
  (`code_block_node` with optional line numbers; comments, strings,
  keywords, numbers, types) and a Markdown subset (`markdown_node`:
  headings, bullets, fenced code, inline bold/italic/code, optional
  column wrapping) built on styled spans.

## [0.15.1] - 2026-12-31

- Spinner & Tabs widgets: `SpinnerState` (braille frames, `advance`/
  `current`, `spinner_node`) and `TabsState` (wrap-around
  Left/Right/h/l handling, clampable `set_selected`, `tabs_node`
  strip with bold selected tab). The demo animates the spinner in
  its header badge and switches Counter/About panels by tab.
- Table widget: `table_node(headers, rows, col_widths)` — bold header,
  separator row, grapheme-safe cell truncation, auto column widths
  from the widest cell when not fixed.
- Slider widget: interactive range state (`SliderState` with
  clamp/step snapping, keyboard incl. PageUp/PageDown/Home/End, and
  click/drag by column) rendered by `slider_node` as a focusable
  bar. The demo's progress bar now runs on it.
- ScrollBox: clipped scrolling viewport (`scrollbox_node` +
  `ScrollState` with wheel and scrollbar-thumb drag handling via
  `handle_mouse`, proportional `scrollbar_geometry`), backed by
  renderer subtree clipping (`Node.clip`, `set_text_clipped`) and
  `hit_id` ancestor-aware picking.
- Docs: platform policy is now explicit — Linux/Termux is the
  supported target; Windows is best-effort (CI compile + native unit
  tests, runtime untested) and macOS is untested. No code changes:
  the library has no platform-specific branches (`term.ui`
  abstracts the terminal).

## [0.15.0] - 2026-12-31

- ScrollBox: clipped scrolling viewport (`scrollbox_node` +
  `ScrollState` wheel/clamp handling + proportional scrollbar);
  `paint_node` gained subtree clipping (`Node.clip`,
  `set_text_clipped`).
- Focus & keyboard deepening: `FocusState.handle_key` (Tab/Shift-Tab
  cycling in the library), `App.on_key_up` for key-release events
  (kitty terminals), and modifier word operations
  (`handle_key_ex` on Input/Textarea: Ctrl/Alt+arrows/B/F word jumps,
  Ctrl+W/U/A/E). The demo's Tab handling now runs through the
  manager and its text editing through `handle_key_ex`.
- Textarea widget: multi-line editing state (`TextareaState` with
  grapheme cursor, line merge/split, paste of multi-line chunks) and
  `textarea_node` viewport rendering that keeps the cursor line
  visible; the demo's input box now uses it.
- Text depth: styled spans (`Span` + `span_node`) — multiple
  independently styled runs in one text node (per-span fg/bg with
  inheritance, additive attributes), plus `text_align`
  (left/center/right) honoured by `paint_node`.

## [0.14.0] - 2026-12-31

- Renderer completion: full text attributes (`bold`/`dim`/`italic`/
  `underline`/`inverse`/`strike` on `Cell` and as `Node` paint
  payload, emitted as minimal SGR transitions in `draw_changes`),
  and a real-cursor API on App (`show_cursor`, `cursor_x/y`,
  DECSCUSR `cursor_style`) with `input_cursor_screen_pos` to place
  it. Paste arrives as chunked text input and focus events are not
  exposed by `term.ui` (documented in the generated API limitations).
- Widget interaction: library tab order — `Node.focusable`,
  `focusable_nodes` (pre-order), and `FocusState`
  (`current`/`next`/`prev`, wrapping, clamped on tree rebuilds).
  Input and List nodes are focusable by default (`input`/`list` ids);
  the demo's Tab/Shift-Tab now runs through the manager.

## [0.13.0] - 2026-12-31

- Input cursor is now grapheme-indexed: movement, insertion, and
  deletion operate on whole clusters (combining sequences, ZWJ
  chains, flags), and display/viewport logic (including the width
  used by wrapping) is grapheme-based. ASCII behavior is unchanged.
- Layout sizing constraints: percent sizes (`width_pct`/`height_pct`
  of the parent's content box), flex `shrink` weights for overflow
  (floored at each child's min size), and `min_width`/`max_width`/
  `min_height`/`max_height` clamps (min wins over max). All default
  to no-ops, so existing layouts are unchanged.
- Layout sizing completeness: `aspect_ratio` derives the auto axis
  from the definite one (explicit or percent), and min/max-content
  keywords (`sizing_min_content`/`sizing_max_content` as width/height
  values, with `min_content_size` measuring the smallest
  non-overflowing size — longest word for text leaves).

## [0.12.0] - 2026-12-30

- Renderer: `plan_runs` extracts draw-run planning as a pure, tested
  function, and `draw_changes` now emits only the style sequences
  that actually change between runs (no per-run reset). The bench
  pipeline (now including `plan_runs`) is unchanged within noise:
  ~1.4k fps for 2000 80×24 frames on the loaded dev machine.

## [0.11.0] - 2026-12-30

- Windows: demo and `examples/counter` cross-compile for
  Windows/amd64 in CI (mingw); no platform-specific code changes were
  needed — `term.ui` reports 1-based mouse coordinates on both
  platforms. Cross-compiled binaries build without Boehm GC (V
  limitation).
- CI: native Windows job (`windows-latest` + prebuilt V 0.5.3) runs
  the `vtui` unit tests and builds/smoke-starts the demo on Windows
  itself, in addition to the Linux cross-compile check.
- Docs: the README's Platform support section states the Windows
  limitation explicitly (native tests pass in CI; interactive runtime
  untested — CI has no console — left for users to exercise).

## [0.10.0] - 2026-12-30

- Unicode graphemes (breaking): `Cell.ch` is now a grapheme cluster
  string instead of a single rune. New `split_graphemes`/`grapheme_width`
  give correct widths for combining sequences (marks are preserved,
  not dropped), ZWJ emoji chains, VS16 emoji presentation,
  skin-tone modifiers, and regional-indicator flag pairs.
- Mouse drag in the demo: `mouse_drag` selects list rows under the
  pointer and drags the progress bar to set its ratio (progress nodes
  carry id `progress`).

## [0.9.0] - 2026-12-30

- Layout absolute positioning: `Layout.absolute` with `offset_x`/
  `offset_y` places a child at the parent's content origin plus the
  offset (explicit or natural size), outside flow — it does not
  affect siblings, grow/justify, wrap packing, or natural size. The
  demo shows a header badge placed this way.
- Layout wrap: `Layout.wrap` breaks children into multiple lines when
  they exceed the container's main-axis size at layout time (grow and
  justify then apply per line; `natural_size` stays single-line). The
  demo enables it on the body row for narrow terminals.
- Docs: `docs/api.md` is now fully generated from the vtui doc
  comments by `docs/generate_docs.v`; CI regenerates it and fails on
  drift. The earlier hand-written summary was replaced.

## [0.8.0] - 2026-12-30

- App resize events: `.resized` events now mark the frame dirty
  explicitly and notify the optional `on_resize(width, height)` hook
  (the per-frame size poll remains as a safety net).
- External consumption verified end-to-end: `v install --git` installs
  this repo as module `v_tui`; consumers import the library as
  `v_tui.vtui`. Documented in the README.

## [0.7.0] - 2026-12-30

- Renderer grapheme-lite joining: ZWJ emoji sequences keep only their
  first glyph (2 columns), VS16 upgrades a preceding width-1 glyph to
  wide, and skin-tone modifiers/variation selectors are width-0 in
  `rune_width`. Combining marks remain skipped.

## [0.6.0] - 2026-12-30

- Focus ring: `Node.ring` makes `paint_node` draw a `+---+`/`|` border
  around the node's rect (after its children, in the node's fg color).
  The demo rings the Input/List/Counter box matching the Tab focus.

## [0.5.0] - 2026-12-30

- Mouse support in the App facade: opt-in `mouse_enabled`, `on_mouse`
  hook with coordinates normalized to 0-based, `App.last_root`, and
  `hit_test` for picking nodes (List rows carry `item:<index>` ids;
  the demo selects rows on click and on wheel scroll).
- Bench: `examples/bench` measures the frame pipeline (build → layout
  → paint → diff) — ~17k frames/sec on the development machine.

## [0.4.0] - 2026-12-30

- Widgets depth: scrolling List window (`list_node_window` +
  `ListState.visible_range`, selection-centered), Input viewport
  (`input_node_width`, cursor always visible), and word-wrapping text
  (`wrapped_text_node`, column-aware with hard breaks). The demo
  exercises all three.
- Layout: `gap` between children along the main axis, and per-side
  padding/margin overrides (`padding_top/right/bottom/left`,
  `margin_*`, `-1` = fall back to the uniform value). Helpers
  `Layout.pad_*`/`mar_*` expose the effective values. Fully
  backward compatible with the uniform fields.

## [0.3.0] - 2026-12-30

- Renderer: double-width rune support (CJK/emoji) — `rune_width`,
  continuation cells `Cell.cont`, pair maintenance on overwrite, and
  column-based intrinsic text width. Combining marks are skipped.
- CI: runtime smoke test of the demo via tmux (screen capture, send
  Tab/+/Esc, assert the text changes) in addition to unit tests and
  builds. Smoke keys are sent separately: `term.ui` coalesces batched
  input bytes into a single event.
- Docs: all GitHub-visible documentation (README, CHANGELOG, repo
  About, code comments) switched to English; README shortened with
  details in the `v doc` comments; badges added (CI, license, version,
  language, platform, Saweria).

## [0.2.0] - 2026-12-30

- App facade (`vtui/app.v`): `new_app(scene)`, `on_key`/`dirty_check`
  hooks, `run()` — the event loop + layout + paint + diff now live in
  the library; the root demo and `examples/counter` use it.
  `paint_node` moved up into `vtui/widgets.v`.
- CI: GitHub Actions workflow (build V from source, test `vtui`, build
  the demo + examples) green.

## [0.1.0] - 2026-12-30

First release. Tag v0.1.0 and the GitHub release were published via
the deployer flow (repo: MinatoAka/v-tui).

- **M0 — Scaffold**: MIT LICENSE, README, `v.mod`; V 0.5.3 toolchain
  verified on Termux (`v version`).
- **M1 — Renderer**: `vtui.CellBuffer` + diff renderer with
  run-grouping and full repaint on resize.
- **M2 — Layout**: flex-lite — row/column, grow, padding, margin,
  explicit sizes, justify/align.
- **M3 — Widgets**: Box, Text/label, Input (single line + cursor),
  List (↑↓/j/k navigation), Progress; pure widget state with key handling.
- **M4 — Reactive**: `Signal[T]` (get/set/version) + `Tracker`
  render-on-dirty; interactive counter example.
- **Examples**: `examples/hello` (static text via buffer) and
  `examples/counter` (Signal + Tracker).

### Development fix notes

- `term.ui` coordinates are 1-based (raw CUP); the renderer adapter
  converts the buffer's 0-based coordinates with `+1` (see
  `draw_changes`).
