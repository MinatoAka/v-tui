# v-tui API summary

This is a condensed, hand-written summary of the `vtui` module API.
The canonical documentation is the doc comments in the source —
generate the full reference with `v doc ./vtui`. If the two disagree,
the source comments win.

Consumers install the library with `v install --git
https://github.com/MinatoAka/v-tui` and import it as `v_tui.vtui`.

## CellBuffer and diff renderer (`cellbuffer.v`)

- `Cell` — one screen cell: `ch rune`, `fg`/`bg` (`tui.Color`), `bold`,
  and `cont` (marks the second cell of a double-width rune).
- `blank_cell() Cell` — default empty cell (space, white fg, black bg).
- `CellBuffer` — fixed-size row-major buffer (`width`, `height`, `cells`).
- `new_cell_buffer(width, height)` — blank-filled buffer; negative
  dimensions clamp to 0.
- `get_cell(x, y)` — out of bounds returns `blank_cell()`;
  `set_cell(x, y, cell)` — out of bounds is a no-op and maintains
  wide-rune pairs when overwritten.
- `set_text(x, y, text, fg, bg)` — writes a string with a uniform style.
  Double-width runes (CJK/emoji) take two cells; zero-width runes are
  skipped. Grapheme-lite joining: a ZWJ sequence keeps only its first
  glyph, VS16 upgrades a preceding width-1 glyph to wide, skin-tone
  modifiers are dropped. Combining marks are skipped. Clipped at the
  edges (a wide rune at the edge is dropped whole).
- `fill_rect(x, y, w, h, cell)`, `clear(cell)`, `clone()`.
- `rune_width(r) int` — column width: 2 for CJK/emoji, 0 for control
  characters, combining marks, ZWJ, variation selectors, and skin-tone
  modifiers; 1 otherwise.
- `Change` — one changed cell `{x, y, cell}`.
- `diff_cells(prev, next) []Change` — row-major changes; size mismatch
  reports every cell of `next` (full repaint).
- `draw_changes(ctx, changes)` — the sole L0 drawing adapter: groups
  adjacent same-style runs on a row into one `draw_text` and skips
  continuation cells. It converts the buffer's 0-based coordinates to
  term.ui's raw 1-based CUP coordinates with `+1`.

## Layout (`layout.v`)

- Enums: `Direction` (`.column`/`.row`), `Justify`
  (`.start`/`.center`/`.end`), `Align`
  (`.start`/`.center`/`.end`/`.stretch`).
- `Layout` — `direction`, explicit `width`/`height` (>= 0, -1 = auto),
  `grow`, `gap` (spacing between children on the main axis), uniform
  `padding`/`margin` with per-side overrides
  (`padding_top/right/bottom/left`, `margin_*`; -1 = fall back to the
  uniform value), `justify`, `align`. Effective values:
  `pad_top()`/`pad_right()`/`pad_bottom()`/`pad_left()` and
  `mar_top()`/`mar_right()`/`mar_bottom()`/`mar_left()`.
- `Node` — layout tree node: `layout`, `intrinsic_width/height`,
  `children`, laid-out rect `x/y/w/h`, plus paint payload `text`, `id`,
  `fg`, `bg`, `paint_bg`, `ring` (focus border).
- Constructors: `leaf_node(w, h)`, `text_node(text)` (intrinsic width =
  sum of rune column widths), `container_node(layout, children)`.
- `natural_size(node) (int, int)` — bottom-up measured size with
  explicit sizes overriding.
- `layout_root(mut root, width, height)` — top-down layout;
  `hit_test(node, x, y) ?&Node` — deepest node containing a point
  (later children win).

## Widgets (`widgets.v`)

- `box(layout, bg, children)` — container with painted background.
- `text_label(text, fg)`.
- `progress_bar(width, ratio)` — `[####------]` text bar, ratio clamped
  to 0..1 (rounded to the nearest cell).
- `ListState` (`items`, `selected`) with `new_list_state(items)` and
  `handle_key(code)`: Up/`k`, Down/`j`, clamped without wrap; returns
  true when the selection changed.
- `list_node(items, selected, width)` — all rows; the selected row is
  marked `> ` on indigo. Rows carry ids `item:<index>`.
- `list_node_window(items, selected, width, height)` — only the
  `height`-row window around the selection (see `list_window_range`
  and `ListState.visible_range(height)`).
- `InputState` (`text`, `cursor` as a rune index) with `handle_key(code,
  input)`: Backspace/Delete erase, Left/Right/Home/End move, Enter is
  consumed unchanged, text (utf8/ascii from the event) is inserted at
  the cursor. Returns true on change or Enter.
- `input_node(state)` — text with `_` cursor marker;
  `input_node_width(state, width)` —viewport-constrained variant that
  always keeps the cursor visible.
- `wrapped_text_node(text, width)` — column of lines wrapped to
  `width` columns (greedy word wrap, hard breaks for overlong words).
- `paint_node(mut b, node, inherited)` — paints a laid-out tree into a
  buffer (background fill, text with inherited bg, focus ring last).

## Reactive (`reactive.v`)

- `Signal[T]` — `signal(initial)`, `get()`, `set(v)` (returns true and
  bumps `version()` only on actual change; `T` must be comparable),
  `update(fn)`.
- `Tracker` — `new_tracker()`, `watch(mut tracker, name, signal)`
  (generic free function; first watch per name is always true), and
  `invalidate_all()`.

## App facade (`app.v`)

- `new_app(scene_fn) &App`; hooks are plain function fields:
  - `scene: SceneFn` — `fn () Node`, builds the tree per redraw.
  - `on_key: ?KeyFn` — `fn (&Event) bool`; true = handled + redraw,
    false = App default (Esc, and `q` when `exit_on_q`).
  - `on_mouse: ?MouseFn` — `fn (&Event) bool`; events arrive with
    coordinates normalized to 0-based; enable with `mouse_enabled`.
  - `on_resize: ?ResizeFn` — `fn (width, height)` notification;
    App marks the frame dirty on resize regardless.
  - `dirty_check: ?DirtyFn` — `fn () bool`, typically
    `vtui.watch(...)` over your Signals.
- `title`, `exit_on_q` (default true), `mouse_enabled` (default false),
  `dirty`, and `last_root` (the most recent laid-out tree, for
  `hit_test` from mouse handlers).
- `mark_dirty()`, `check_dirty()` (dirty flag short-circuits the
  callback so signal versions are never consumed spuriously).
- `run() !` — blocks in the term.ui event loop; each dirty frame lays
  out the scene, paints it, and draws only the changed cells. Resize
  (poll or `.resized` event) clears and repaints fully.

Closure note: V closures capture variables by copy. Callbacks should
capture a **pointer** to your state struct (`fn [st]`, `fn [mut st]`)
so mutations stay visible across callbacks; capturing a `Signal` value
directly snapshots a stale copy. See `examples/counter`.

## Known limitations

- Unix/Termux focus; Windows is deferred.
- Layout is flex-lite: no wrap/absolute positioning; text wrapping is
  a widget, not a layout property.
- Combining marks are skipped; `Cell` holds a single rune.
- `term.ui` coalesces consecutive input bytes into one event — send
  synthetic keys one at a time (with a small gap) in automation.
