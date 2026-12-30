module vtui

import term.ui as tui

// Direction adalah arah sumbu utama node container.
pub enum Direction {
	column
	row
}

// Justify adalah penempatan anak sepanjang sumbu utama saat ada ruang sisa
// yang tidak diambil grow.
pub enum Justify {
	start
	center
	end
}

// Align adalah penempatan/ukuran anak sepanjang sumbu silang.
pub enum Align {
	start
	center
	end
	stretch
}

// Layout adalah properti tata letak satu node.
// width/height eksplisit bila >= 0; -1 berarti auto (ukuran intrinsik).
pub struct Layout {
pub mut:
	direction Direction = .column
	width     int       = -1
	height    int       = -1
	grow      int
	padding   int
	margin    int
	justify   Justify = .start
	align     Align   = .start
}

// Node adalah simpul pohon layout: container (punya children) atau leaf
// (ukuran intrinsik). x/y/w/h adalah rect hasil layout (absolut).
// text/bg/paint_bg adalah payload lukis sederhana untuk contoh & widget awal.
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
	fg               tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg               tui.Color
	paint_bg         bool
}

// leaf_node membuat node daun berukuran intrinsik width×height.
pub fn leaf_node(width int, height int) Node {
	return Node{
		intrinsic_width:  width
		intrinsic_height: height
	}
}

// text_node membuat node daun berisi teks satu baris; lebar intrinsiknya
// adalah jumlah lebar kolom rune teks (CJK/emoji = 2).
pub fn text_node(text string) Node {
	mut w := 0
	for r in text.runes() {
		w += rune_width(r)
	}
	return Node{
		intrinsic_width:  w
		intrinsic_height: 1
		text:             text
	}
}

// container_node membuat node container dengan layout dan children.
pub fn container_node(layout Layout, children []Node) Node {
	return Node{
		layout:   layout
		children: children
	}
}

fn clamp_nonneg(v int) int {
	return if v < 0 { 0 } else { v }
}

// natural_size mengukur ukuran alami node: daun dari intrinsik, container
// dari jumlah/maks anak (+ padding); ukuran eksplisit menimpa hasil ukur.
pub fn natural_size(node &Node) (int, int) {
	mut w := node.intrinsic_width
	mut h := node.intrinsic_height
	if node.children.len > 0 {
		mut main_sum := 0
		mut cross_max := 0
		for child in node.children {
			cw, ch := natural_size(child)
			ow := cw + 2 * clamp_nonneg(child.layout.margin)
			oh := ch + 2 * clamp_nonneg(child.layout.margin)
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
		pad := clamp_nonneg(node.layout.padding)
		if node.layout.direction == .row {
			w = main_sum + 2 * pad
			h = cross_max + 2 * pad
		} else {
			w = cross_max + 2 * pad
			h = main_sum + 2 * pad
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

// layout_root menata pohon mulai root pada rect (0, 0, width, height).
pub fn layout_root(mut root Node, width int, height int) {
	layout_node(mut root, 0, 0, width, height)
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
	pad := clamp_nonneg(node.layout.padding)
	content_x := x + pad
	content_y := y + pad
	content_w := clamp_nonneg(w - 2 * pad)
	content_h := clamp_nonneg(h - 2 * pad)
	content_main := if is_row { content_w } else { content_h }
	content_cross := if is_row { content_h } else { content_w }

	// Ukuran alami semua anak.
	mut naturals_w := []int{}
	mut naturals_h := []int{}
	for child in node.children {
		cw, ch := natural_size(child)
		naturals_w << cw
		naturals_h << ch
	}

	// Distribusi ruang sisa sumbu utama: grow dulu, lalu justify.
	mut total_grow := 0
	mut used_main := 0
	for i, child in node.children {
		if child.layout.grow > 0 {
			total_grow += child.layout.grow
		}
		nat_main := if is_row { naturals_w[i] } else { naturals_h[i] }
		used_main += nat_main + 2 * clamp_nonneg(child.layout.margin)
	}
	leftover := content_main - used_main
	mut main_sizes := []int{}
	for i in 0 .. node.children.len {
		main_sizes << if is_row { naturals_w[i] } else { naturals_h[i] }
	}
	mut justify_offset := 0
	if leftover > 0 && total_grow > 0 {
		mut distributed := 0
		for i, child in node.children {
			if child.layout.grow > 0 {
				extra := leftover * child.layout.grow / total_grow
				main_sizes[i] += extra
				distributed += extra
			}
		}
		mut rem := leftover - distributed
		for i, child in node.children {
			if rem <= 0 {
				break
			}
			if child.layout.grow > 0 {
				main_sizes[i]++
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

	// Tempatkan anak satu per satu, lalu tata rekursif.
	mut cursor := justify_offset
	for i in 0 .. node.children.len {
		child := node.children[i]
		margin := clamp_nonneg(child.layout.margin)
		nat_cross := if is_row { naturals_h[i] } else { naturals_w[i] }
		mut cross_size := nat_cross
		explicit_cross := if is_row { child.layout.height } else { child.layout.width }
		if node.layout.align == .stretch && explicit_cross < 0 {
			cross_size = clamp_nonneg(content_cross - 2 * margin)
		}
		mut cross_offset := margin
		if node.layout.align == .center {
			cross_offset = margin + clamp_nonneg(content_cross - cross_size - 2 * margin) / 2
		} else if node.layout.align == .end {
			cross_offset = margin + clamp_nonneg(content_cross - cross_size - 2 * margin)
		}
		child_x := if is_row { content_x + cursor + margin } else { content_x + cross_offset }
		child_y := if is_row { content_y + cross_offset } else { content_y + cursor + margin }
		child_w := if is_row { main_sizes[i] } else { cross_size }
		child_h := if is_row { cross_size } else { main_sizes[i] }
		cursor += (if is_row { child_w } else { child_h }) + 2 * margin

		mut copy_child := child
		layout_node(mut copy_child, child_x, child_y, child_w, child_h)
		node.children[i] = copy_child
	}
}
