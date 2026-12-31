module vtui

import term.ui as tui

// Direction is a container node's main-axis direction.
pub enum Direction {
	column
	row
}

// Justify placement of children along the main axis when leftover space
// is not consumed by grow.
pub enum Justify {
	start
	center
	end
}

// Align is the placement/sizing of children along the cross axis.
pub enum Align {
	start
	center
	end
	stretch
}

// sizing_min_content as a width/height value: size to the smallest
// non-overflowing size (see min_content_size).
pub const sizing_min_content = -2

// sizing_max_content as a width/height value: size to the natural
// single-line size (same as auto for containers, explicit for leaves).
pub const sizing_max_content = -3

// TextAlign is horizontal alignment of a node's text within its rect.
pub enum TextAlign {
	left
	center
	right
}

// Span is one styled run inside a node's spans payload. A span's fg/bg
// apply only when has_fg/has_bg are set; otherwise they inherit the
// node's colors. Span attributes are additive over the node's own.
pub struct Span {
pub mut:
	text      string
	fg        tui.Color
	bg        tui.Color
	has_fg    bool
	has_bg    bool
	bold      bool
	dim       bool
	italic    bool
	underline bool
	inverse   bool
	strike    bool
	// link, when non-empty, makes this span a terminal hyperlink
	// (OSC 8) emitted by the renderer around the span's cells.
	link string
}

// Layout holds one node's layout properties.
// width/height are explicit when >= 0, sizing_min_content (-2) or
// sizing_max_content (-3) keywords, or -1 for auto (intrinsic size).
// width_pct/height_pct (>= 0) size the node as a percentage of the
// parent's content box on that axis; ignored by natural_size (which
// has no parent size) and by absolute sizing fallback order:
// explicit > percent > natural. min_* (default 0) and max_* (-1 =
// none) clamp the resolved size on each axis (min wins over max).
// shrink is the flex-shrink weight used when a line overflows.
// padding/margin are uniform defaults; the per-side fields override
// them on their side when >= 0 (-1 means "use the uniform value").
// gap is the spacing between consecutive children along the main axis.
pub struct Layout {
pub mut:
	direction  Direction = .column
	width      int       = -1
	height     int       = -1
	width_pct  int       = -1
	height_pct int       = -1
	min_width  int
	max_width  int = -1
	min_height int
	max_height int = -1
	shrink     int
	grow       int
	// aspect_ratio (width/height) derives the auto axis from the
	// definite one (explicit or percent) when > 0; 0 disables it.
	aspect_ratio f64
	gap          int
	// wrap breaks children into multiple lines when they exceed the
	// container's main-axis size at layout time. natural_size stays
	// single-line, so wrap takes effect when the container receives a
	// bounded size (explicit width/height or grow/stretch from parent).
	wrap bool
	// absolute removes the node from flow: it is placed at the parent's
	// content origin plus (offset_x, offset_y), sized by its explicit
	// or natural size. Absolute children do not affect siblings,
	// grow/justify, wrap packing, or the parent's natural size.
	absolute       bool
	offset_x       int
	offset_y       int
	padding        int
	padding_top    int = -1
	padding_right  int = -1
	padding_bottom int = -1
	padding_left   int = -1
	margin         int
	margin_top     int     = -1
	margin_right   int     = -1
	margin_bottom  int     = -1
	margin_left    int     = -1
	justify        Justify = .start
	align          Align   = .start
}

// Node is a layout-tree node: a container (has children) or a leaf
// (intrinsic size). x/y/w/h is the laid-out rect (absolute).
// text/bg/paint_bg are a simple paint payload for examples & early widgets.
pub struct Node {
pub mut:
	layout           Layout
	intrinsic_width  int
	intrinsic_height int
	children         []Node
	x                int
	y                int
	w                int
	h                int
	text             string
	// spans, when non-empty, replaces `text` as the paint payload:
	// each span is painted left-to-right with its own style.
	spans      []Span
	text_align TextAlign = .left
	id         string
	fg         tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg         tui.Color
	paint_bg   bool
	// clip clips this node's whole subtree painting (fill, text,
	// children, ring) to the node's rect.
	clip bool
	// ring draws a focus border around the node's rect when painted.
	ring bool
	// focusable marks the node as a tab stop for FocusState cycling
	// (see focusable_nodes). `id` is the stable name apps key on.
	focusable bool
	// Text attributes applied to this node's text cells when painted
	// (mirrors the Cell attribute fields).
	bold      bool
	dim       bool
	italic    bool
	underline bool
	inverse   bool
	strike    bool
}

// leaf_node creates a leaf node with intrinsic size width×height.
pub fn leaf_node(width int, height int) Node {
	return Node{
		intrinsic_width:  width
		intrinsic_height: height
	}
}

// text_node creates a leaf node holding one line of text; its intrinsic
// width is the sum of the runes' column widths (CJK/emoji = 2).
pub fn text_node(text string) Node {
	mut w := 0
	for g in split_graphemes(text) {
		w += grapheme_width(g)
	}
	return Node{
		intrinsic_width:  w
		intrinsic_height: 1
		text:             text
	}
}

// container_node creates a container node with the given layout and children.
pub fn container_node(layout Layout, children []Node) Node {
	return Node{
		layout:   layout
		children: children
	}
}

fn clamp_nonneg(v int) int {
	return if v < 0 { 0 } else { v }
}

// clamp_size applies max then min (min wins), with maxv < 0 = unbounded.
fn clamp_size(v int, minv int, maxv int) int {
	mut r := v
	if maxv >= 0 && r > maxv {
		r = maxv
	}
	if r < minv {
		r = minv
	}
	return r
}

fn side_or(side int, uniform int) int {
	if side >= 0 {
		return side
	}
	return clamp_nonneg(uniform)
}

// pad_top returns the effective top padding (per-side wins over uniform).
pub fn (l &Layout) pad_top() int {
	return side_or(l.padding_top, l.padding)
}

pub fn (l &Layout) pad_right() int {
	return side_or(l.padding_right, l.padding)
}

pub fn (l &Layout) pad_bottom() int {
	return side_or(l.padding_bottom, l.padding)
}

pub fn (l &Layout) pad_left() int {
	return side_or(l.padding_left, l.padding)
}

pub fn (l &Layout) mar_top() int {
	return side_or(l.margin_top, l.margin)
}

pub fn (l &Layout) mar_right() int {
	return side_or(l.margin_right, l.margin)
}

pub fn (l &Layout) mar_bottom() int {
	return side_or(l.margin_bottom, l.margin)
}

pub fn (l &Layout) mar_left() int {
	return side_or(l.margin_left, l.margin)
}

// natural_size measures a node's natural size: leaves from their
// intrinsic size, containers from the sum/max of children (+ padding);
// explicit sizes override the measured result.
pub fn natural_size(node &Node) (int, int) {
	mut w := node.intrinsic_width
	mut h := node.intrinsic_height
	if node.children.len > 0 {
		mut main_sum := 0
		mut cross_max := 0
		mut flow_count := 0
		for child in node.children {
			if child.layout.absolute {
				continue
			}
			flow_count++
			cw, ch := natural_size(child)
			ow := cw + child.layout.mar_left() + child.layout.mar_right()
			oh := ch + child.layout.mar_top() + child.layout.mar_bottom()
			if node.layout.direction == .row {
				main_sum += ow
				if oh > cross_max {
					cross_max = oh
				}
			} else {
				main_sum += oh
				if ow > cross_max {
					cross_max = ow
				}
			}
		}
		if flow_count > 1 {
			main_sum += clamp_nonneg(node.layout.gap) * (flow_count - 1)
		}
		if node.layout.direction == .row {
			w = main_sum + node.layout.pad_left() + node.layout.pad_right()
			h = cross_max + node.layout.pad_top() + node.layout.pad_bottom()
		} else {
			w = cross_max + node.layout.pad_left() + node.layout.pad_right()
			h = main_sum + node.layout.pad_top() + node.layout.pad_bottom()
		}
	}
	if node.layout.width == sizing_min_content {
		mw, _ := min_content_size(node)
		w = mw
	}
	if node.layout.height == sizing_min_content {
		_, mh := min_content_size(node)
		h = mh
	}
	if node.layout.width >= 0 {
		w = node.layout.width
	}
	if node.layout.height >= 0 {
		h = node.layout.height
	}
	if node.layout.aspect_ratio > 0 {
		if node.layout.width >= 0 && node.layout.height < 0 {
			h = int(f64(w) / node.layout.aspect_ratio + 0.5)
		} else if node.layout.height >= 0 && node.layout.width < 0 {
			w = int(f64(h) * node.layout.aspect_ratio + 0.5)
		}
	}
	w = clamp_size(w, node.layout.min_width, node.layout.max_width)
	h = clamp_size(h, node.layout.min_height, node.layout.max_height)
	return w, h
}

// min_content_size measures the smallest non-overflowing size: text
// leaves take their longest word, other leaves their intrinsic size,
// containers combine children's min-content sizes (single line, plus
// gap and padding). Absolute children are excluded, as in
// natural_size. Explicit width/height override per axis; min/max
// clamps apply last.
pub fn min_content_size(node &Node) (int, int) {
	mut w := 0
	mut h := 0
	if node.children.len == 0 {
		if node.text.len > 0 {
			mut longest := 0
			for word in node.text.split(' ') {
				mut ww := 0
				for g in split_graphemes(word) {
					ww += grapheme_width(g)
				}
				if ww > longest {
					longest = ww
				}
			}
			w = longest
			h = 1
		} else {
			w = node.intrinsic_width
			h = node.intrinsic_height
		}
	} else {
		mut main_sum := 0
		mut cross_max := 0
		mut flow_count := 0
		for child in node.children {
			if child.layout.absolute {
				continue
			}
			flow_count++
			cw, ch := min_content_size(child)
			ow := cw + child.layout.mar_left() + child.layout.mar_right()
			oh := ch + child.layout.mar_top() + child.layout.mar_bottom()
			if node.layout.direction == .row {
				main_sum += ow
				if oh > cross_max {
					cross_max = oh
				}
			} else {
				main_sum += oh
				if ow > cross_max {
					cross_max = ow
				}
			}
		}
		if flow_count > 1 {
			main_sum += clamp_nonneg(node.layout.gap) * (flow_count - 1)
		}
		if node.layout.direction == .row {
			w = main_sum + node.layout.pad_left() + node.layout.pad_right()
			h = cross_max + node.layout.pad_top() + node.layout.pad_bottom()
		} else {
			w = cross_max + node.layout.pad_left() + node.layout.pad_right()
			h = main_sum + node.layout.pad_top() + node.layout.pad_bottom()
		}
	}
	if node.layout.width >= 0 {
		w = node.layout.width
	}
	if node.layout.height >= 0 {
		h = node.layout.height
	}
	w = clamp_size(w, node.layout.min_width, node.layout.max_width)
	h = clamp_size(h, node.layout.min_height, node.layout.max_height)
	return w, h
}

// layout_root lays out the tree with the root at rect (0, 0, width, height).
pub fn layout_root(mut root Node, width int, height int) {
	layout_node(mut root, 0, 0, width, height)
}

// focusable_nodes collects focusable nodes in pre-order (the tab
// order a FocusState cycles through).
pub fn focusable_nodes(root &Node) []&Node {
	mut out := []&Node{}
	if root.focusable {
		out << root
	}
	for i in 0 .. root.children.len {
		for n in focusable_nodes(&root.children[i]) {
			out << n
		}
	}
	return out
}

// find_by_id returns the first node (pre-order) with the given id,
// or none when no node carries it.
pub fn find_by_id(root &Node, id string) ?&Node {
	if root.id == id {
		return root
	}
	for i in 0 .. root.children.len {
		if hit := find_by_id(&root.children[i], id) {
			return hit
		}
	}
	return none
}

fn hit_id_rec(node &Node, x int, y int) (string, bool) {
	if x < node.x || x >= node.x + node.w || y < node.y || y >= node.y + node.h {
		return '', false
	}
	mut best := node.id
	mut i := node.children.len - 1
	for i >= 0 {
		child_id, found := hit_id_rec(&node.children[i], x, y)
		if found {
			if child_id.len > 0 {
				best = child_id
			}
			return best, true
		}
		i--
	}
	return best, true
}

// hit_id returns the id of the deepest hit node that has one,
// searching upward through its ancestors; '' when nothing with an
// id is hit (or the point is outside the tree).
pub fn hit_id(root &Node, x int, y int) string {
	id, _ := hit_id_rec(root, x, y)
	return id
}

// hit_test returns the deepest node containing point (x, y) in absolute
// buffer coordinates, or none when the point is outside `node`.
// Later children win over earlier ones (they paint on top).
pub fn hit_test(node &Node, x int, y int) ?&Node {
	if x < node.x || x >= node.x + node.w || y < node.y || y >= node.y + node.h {
		return none
	}
	mut i := node.children.len - 1
	for i >= 0 {
		if hit := hit_test(&node.children[i], x, y) {
			return hit
		}
		i--
	}
	return node
}

fn layout_node(mut node Node, x int, y int, w int, h int) {
	node.x = x
	node.y = y
	node.w = w
	node.h = h
	if node.children.len == 0 {
		return
	}
	is_row := node.layout.direction == .row
	content_x := x + node.layout.pad_left()
	content_y := y + node.layout.pad_top()
	content_w := clamp_nonneg(w - node.layout.pad_left() - node.layout.pad_right())
	content_h := clamp_nonneg(h - node.layout.pad_top() - node.layout.pad_bottom())
	content_main := if is_row { content_w } else { content_h }
	content_cross := if is_row { content_h } else { content_w }
	gap := clamp_nonneg(node.layout.gap)

	// Natural size of every child.
	mut naturals_w := []int{}
	mut naturals_h := []int{}
	for child in node.children {
		cw, ch := natural_size(child)
		naturals_w << cw
		naturals_h << ch
	}

	// Base sizes per child: natural, overridden by percent-of-content
	// on each axis when set (then clamped by min/max). Outer sizes add
	// margins on top of the bases.
	mut base_main := []int{}
	mut base_cross := []int{}
	mut outer_main := []int{}
	mut outer_cross := []int{}
	for i, child in node.children {
		nat_main := if is_row { naturals_w[i] } else { naturals_h[i] }
		nat_cross := if is_row { naturals_h[i] } else { naturals_w[i] }
		pct_main := if is_row { child.layout.width_pct } else { child.layout.height_pct }
		pct_cross := if is_row { child.layout.height_pct } else { child.layout.width_pct }
		min_main := if is_row { child.layout.min_width } else { child.layout.min_height }
		max_main := if is_row { child.layout.max_width } else { child.layout.max_height }
		min_cross := if is_row { child.layout.min_height } else { child.layout.min_width }
		max_cross := if is_row { child.layout.max_height } else { child.layout.max_width }
		kw_main := if is_row { child.layout.width } else { child.layout.height }
		kw_cross := if is_row { child.layout.height } else { child.layout.width }
		mut bm := if pct_main >= 0 {
			clamp_size(content_main * pct_main / 100, min_main, max_main)
		} else if kw_main == sizing_min_content {
			mcw, mch := min_content_size(child)
			if is_row { mcw } else { mch }
		} else {
			nat_main
		}
		mut bc := if pct_cross >= 0 {
			clamp_size(content_cross * pct_cross / 100, min_cross, max_cross)
		} else if kw_cross == sizing_min_content {
			mcw2, mch2 := min_content_size(child)
			if is_row { mch2 } else { mcw2 }
		} else {
			nat_cross
		}
		if child.layout.aspect_ratio > 0 {
			main_def := kw_main >= 0 || pct_main >= 0
			cross_def := kw_cross >= 0 || pct_cross >= 0
			if main_def && !cross_def {
				bc = clamp_size(int(f64(bm) / child.layout.aspect_ratio + 0.5), min_cross, max_cross)
			} else if cross_def && !main_def {
				bm = clamp_size(int(f64(bc) * child.layout.aspect_ratio + 0.5), min_main, max_main)
			}
		}
		base_main << bm
		base_cross << bc
		main_margins := if is_row {
			child.layout.mar_left() + child.layout.mar_right()
		} else {
			child.layout.mar_top() + child.layout.mar_bottom()
		}
		cross_margins := if is_row {
			child.layout.mar_top() + child.layout.mar_bottom()
		} else {
			child.layout.mar_left() + child.layout.mar_right()
		}
		outer_main << bm + main_margins
		outer_cross << bc + cross_margins
	}

	// Partition flow vs absolute children.
	mut flow_idx := []int{}
	mut abs_idx := []int{}
	for i in 0 .. node.children.len {
		if node.children[i].layout.absolute {
			abs_idx << i
		} else {
			flow_idx << i
		}
	}

	// Split children into lines (a single line unless wrap is on).
	mut lines := [][]int{}
	if node.layout.wrap {
		mut cur := []int{}
		mut cur_used := 0
		for i in flow_idx {
			mut add := outer_main[i]
			if cur.len > 0 {
				add += gap
			}
			if cur.len > 0 && cur_used + add > content_main {
				lines << cur.clone()
				cur = []
				cur_used = 0
				add = outer_main[i]
			}
			cur << i
			cur_used += add
		}
		if cur.len > 0 {
			lines << cur.clone()
		}
	} else {
		lines << flow_idx.clone()
	}

	mut main_sizes := base_main.clone()

	// Per line: distribute leftover main-axis space (grow first, then
	// justify) and measure the line's cross size. Without wrap there is
	// a single line spanning the container's whole cross size.
	mut line_justify := []int{}
	mut line_crosses := []int{}
	for line in lines {
		mut used := 0
		mut total_grow := 0
		mut total_shrink := 0
		mut cross_max := 0
		for idx in line {
			used += outer_main[idx]
			if node.children[idx].layout.grow > 0 {
				total_grow += node.children[idx].layout.grow
			}
			if node.children[idx].layout.shrink > 0 {
				total_shrink += node.children[idx].layout.shrink
			}
			if outer_cross[idx] > cross_max {
				cross_max = outer_cross[idx]
			}
		}
		if line.len > 1 {
			used += gap * (line.len - 1)
		}
		leftover := content_main - used
		mut justify_offset := 0
		if leftover < 0 && total_shrink > 0 {
			// Overflow: shrink proportionally, never below each
			// child's min size on the main axis.
			mut deficit := -leftover
			mut removed := 0
			for idx in line {
				sh := node.children[idx].layout.shrink
				if sh > 0 {
					floor_i := if is_row {
						node.children[idx].layout.min_width
					} else {
						node.children[idx].layout.min_height
					}
					planned := deficit * sh / total_shrink
					mut can := main_sizes[idx] - floor_i
					if can < 0 {
						can = 0
					}
					red := if planned > can { can } else { planned }
					main_sizes[idx] -= red
					removed += red
				}
			}
			mut rem := deficit - removed
			mut guard := 0
			for rem > 0 && guard < 10000 {
				mut progressed := false
				for idx in line {
					if rem <= 0 {
						break
					}
					floor_i := if is_row {
						node.children[idx].layout.min_width
					} else {
						node.children[idx].layout.min_height
					}
					if node.children[idx].layout.shrink > 0 && main_sizes[idx] > floor_i {
						main_sizes[idx]--
						rem--
						progressed = true
					}
				}
				if !progressed {
					break
				}
				guard++
			}
		} else if leftover > 0 && total_grow > 0 {
			mut distributed := 0
			for idx in line {
				if node.children[idx].layout.grow > 0 {
					extra := leftover * node.children[idx].layout.grow / total_grow
					main_sizes[idx] += extra
					distributed += extra
				}
			}
			mut rem := leftover - distributed
			for idx in line {
				if rem <= 0 {
					break
				}
				if node.children[idx].layout.grow > 0 {
					main_sizes[idx]++
					rem--
				}
			}
		} else if leftover > 0 {
			justify_offset = match node.layout.justify {
				.start { 0 }
				.center { leftover / 2 }
				.end { leftover }
			}
		}
		line_justify << justify_offset
		line_crosses << if node.layout.wrap { cross_max } else { content_cross }
	}

	// Place children line by line, then recurse into each.
	mut cross_cursor := 0
	for li, line in lines {
		line_cross := line_crosses[li]
		mut cursor := line_justify[li]
		for pos, i in line {
			child := node.children[i]
			main_start := if is_row { child.layout.mar_left() } else { child.layout.mar_top() }
			main_end := if is_row { child.layout.mar_right() } else { child.layout.mar_bottom() }
			cross_start := if is_row { child.layout.mar_top() } else { child.layout.mar_left() }
			cross_end := if is_row { child.layout.mar_bottom() } else { child.layout.mar_right() }
			mut cross_size := base_cross[i]
			explicit_cross := if is_row { child.layout.height } else { child.layout.width }
			pct_cross := if is_row { child.layout.height_pct } else { child.layout.width_pct }
			if node.layout.align == .stretch && explicit_cross < 0 && pct_cross < 0 {
				cross_size = clamp_nonneg(line_cross - cross_start - cross_end)
			}
			mut cross_offset := cross_start
			if node.layout.align == .center {
				cross_offset = cross_start + clamp_nonneg(line_cross - cross_size - cross_start - cross_end) / 2
			} else if node.layout.align == .end {
				cross_offset = cross_start + clamp_nonneg(line_cross - cross_size - cross_start - cross_end)
			}
			child_x := if is_row {
				content_x + cursor + main_start
			} else {
				content_x + cross_cursor + cross_offset
			}
			child_y := if is_row {
				content_y + cross_cursor + cross_offset
			} else {
				content_y + cursor + main_start
			}
			child_w := if is_row { main_sizes[i] } else { cross_size }
			child_h := if is_row { cross_size } else { main_sizes[i] }
			cursor += (if is_row { child_w } else { child_h }) + main_start + main_end
			if pos < line.len - 1 {
				cursor += gap
			}

			mut copy_child := child
			layout_node(mut copy_child, child_x, child_y, child_w, child_h)
			node.children[i] = copy_child
		}
		cross_cursor += line_cross
		if li < lines.len - 1 {
			cross_cursor += gap
		}
	}

	// Absolute children: placed at the content origin plus their
	// offsets, sized by explicit or natural size. Margins do not apply.
	for i in abs_idx {
		child := node.children[i]
		aw_raw := if child.layout.width >= 0 {
			child.layout.width
		} else if child.layout.width_pct >= 0 {
			content_w * child.layout.width_pct / 100
		} else {
			naturals_w[i]
		}
		ah_raw := if child.layout.height >= 0 {
			child.layout.height
		} else if child.layout.height_pct >= 0 {
			content_h * child.layout.height_pct / 100
		} else {
			naturals_h[i]
		}
		mut awr := aw_raw
		mut ahr := ah_raw
		if child.layout.aspect_ratio > 0 {
			w_def := child.layout.width >= 0 || child.layout.width_pct >= 0
			h_def := child.layout.height >= 0 || child.layout.height_pct >= 0
			if w_def && !h_def {
				ahr = int(f64(awr) / child.layout.aspect_ratio + 0.5)
			} else if h_def && !w_def {
				awr = int(f64(ahr) * child.layout.aspect_ratio + 0.5)
			}
		}
		aw := clamp_size(awr, child.layout.min_width, child.layout.max_width)
		ah := clamp_size(ahr, child.layout.min_height, child.layout.max_height)
		mut copy_child := child
		layout_node(mut copy_child, content_x + child.layout.offset_x,
			content_y + child.layout.offset_y, aw, ah)
		node.children[i] = copy_child
	}
}
