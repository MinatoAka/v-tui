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

// Layout holds one node's layout properties.
// width/height are explicit when >= 0; -1 means auto (intrinsic size).
// padding/margin are uniform defaults; the per-side fields override
// them on their side when >= 0 (-1 means "use the uniform value").
// gap is the spacing between consecutive children along the main axis.
pub struct Layout {
pub mut:
	direction Direction = .column
	width     int       = -1
	height    int       = -1
	grow      int
	gap       int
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
	id               string
	fg               tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg               tui.Color
	paint_bg         bool
	// ring draws a focus border around the node's rect when painted.
	ring bool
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
		for child in node.children {
			if child.layout.absolute {
				continue
			}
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
		if node.children.len > 1 {
			main_sum += clamp_nonneg(node.layout.gap) * (node.children.len - 1)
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
	return w, h
}

// layout_root lays out the tree with the root at rect (0, 0, width, height).
pub fn layout_root(mut root Node, width int, height int) {
	layout_node(mut root, 0, 0, width, height)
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

	// Outer (natural + margins) sizes per child.
	mut outer_main := []int{}
	mut outer_cross := []int{}
	for i, child in node.children {
		nat_main := if is_row { naturals_w[i] } else { naturals_h[i] }
		nat_cross := if is_row { naturals_h[i] } else { naturals_w[i] }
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
		outer_main << nat_main + main_margins
		outer_cross << nat_cross + cross_margins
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

	mut main_sizes := []int{len: node.children.len}
	for i in 0 .. node.children.len {
		main_sizes[i] = if is_row { naturals_w[i] } else { naturals_h[i] }
	}

	// Per line: distribute leftover main-axis space (grow first, then
	// justify) and measure the line's cross size. Without wrap there is
	// a single line spanning the container's whole cross size.
	mut line_justify := []int{}
	mut line_crosses := []int{}
	for line in lines {
		mut used := 0
		mut total_grow := 0
		mut cross_max := 0
		for idx in line {
			used += outer_main[idx]
			if node.children[idx].layout.grow > 0 {
				total_grow += node.children[idx].layout.grow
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
		if leftover > 0 && total_grow > 0 {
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
			nat_cross := if is_row { naturals_h[i] } else { naturals_w[i] }
			mut cross_size := nat_cross
			explicit_cross := if is_row { child.layout.height } else { child.layout.width }
			if node.layout.align == .stretch && explicit_cross < 0 {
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
		aw := if child.layout.width >= 0 { child.layout.width } else { naturals_w[i] }
		ah := if child.layout.height >= 0 { child.layout.height } else { naturals_h[i] }
		mut copy_child := child
		layout_node(mut copy_child, content_x + child.layout.offset_x,
			content_y + child.layout.offset_y, aw, ah)
		node.children[i] = copy_child
	}
}
