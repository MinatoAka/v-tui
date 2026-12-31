module vtui

fn test_column_stacks_children() {
	mut root := container_node(Layout{ direction: .column }, [
		leaf_node(5, 2),
		leaf_node(5, 3),
	])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 0 && root.children[0].y == 0
	assert root.children[0].w == 5 && root.children[0].h == 2
	assert root.children[1].y == 2 && root.children[1].h == 3
}

fn test_row_grow_splits_leftover() {
	mut a := leaf_node(2, 1)
	a.layout.grow = 1
	mut b := leaf_node(2, 1)
	b.layout.grow = 1
	mut root := container_node(Layout{ direction: .row }, [a, b])
	layout_root(mut root, 10, 4)
	// leftover 6, split evenly.
	assert root.children[0].w == 5
	assert root.children[1].w == 5
	assert root.children[1].x == 5
}

fn test_row_grow_remainder_goes_to_first() {
	mut a := leaf_node(2, 1)
	a.layout.grow = 1
	mut b := leaf_node(2, 1)
	b.layout.grow = 1
	mut root := container_node(Layout{ direction: .row }, [a, b])
	layout_root(mut root, 9, 4)
	// leftover 5: 2+2, remainder 1 goes to the first child.
	assert root.children[0].w == 5
	assert root.children[1].w == 4
}

fn test_grow_weighted() {
	mut a := leaf_node(0, 1)
	a.layout.grow = 1
	mut b := leaf_node(0, 1)
	b.layout.grow = 3
	mut root := container_node(Layout{ direction: .row }, [a, b])
	layout_root(mut root, 12, 2)
	assert root.children[0].w == 3
	assert root.children[1].w == 9
	assert root.children[1].x == 3
}

fn test_padding_insets_content() {
	mut root := container_node(Layout{
		direction: .column
		padding:   2
	}, [leaf_node(3, 1)])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 2 && root.children[0].y == 2
}

fn test_margin_offsets_child() {
	mut child := leaf_node(4, 2)
	child.layout.margin = 3
	mut root := container_node(Layout{ direction: .column }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 3 && root.children[0].y == 3
}

fn test_explicit_size_overrides_intrinsic() {
	mut child := leaf_node(4, 2)
	child.layout.width = 9
	child.layout.height = 7
	mut root := container_node(Layout{ direction: .column }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].w == 9 && root.children[0].h == 7
}

fn test_justify_center_and_end() {
	mut root := container_node(Layout{
		direction: .row
		justify:   .center
	}, [leaf_node(4, 1)])
	layout_root(mut root, 12, 3)
	assert root.children[0].x == 4

	mut root2 := container_node(Layout{
		direction: .row
		justify:   .end
	}, [leaf_node(4, 1)])
	layout_root(mut root2, 12, 3)
	assert root2.children[0].x == 8
}

fn test_align_center_and_stretch() {
	mut root := container_node(Layout{
		direction: .row
		align:     .center
	}, [leaf_node(2, 2)])
	layout_root(mut root, 10, 10)
	assert root.children[0].y == 4 && root.children[0].h == 2

	mut root2 := container_node(Layout{
		direction: .row
		align:     .stretch
	}, [leaf_node(2, 2)])
	layout_root(mut root2, 10, 10)
	assert root2.children[0].y == 0 && root2.children[0].h == 10
}

fn test_nested_positions_accumulate() {
	inner := container_node(Layout{ direction: .row }, [leaf_node(3, 1), leaf_node(2, 1)])
	mut root := container_node(Layout{
		direction: .column
		padding:   1
	}, [inner])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 1 && root.children[0].y == 1
	// Children inside inner: absolute x 1, then 1+3.
	assert root.children[0].children[0].x == 1
	assert root.children[0].children[1].x == 4
}

fn test_natural_size_of_container() {
	root := container_node(Layout{
		direction: .row
		padding:   1
	}, [leaf_node(3, 2), leaf_node(4, 1)])
	w, h := natural_size(root)
	// width: 3+4 + padding 2 = 9; height: max(2,1) + 2 = 4.
	assert w == 9
	assert h == 4
}

fn test_hit_test_returns_deepest_node() {
	inner := container_node(Layout{ direction: .row }, [text_node('aa'), text_node('bb')])
	mut root := container_node(Layout{
		direction: .column
		padding:   1
	}, [inner, text_node('tail')])
	layout_root(mut root, 20, 10)
	hit := hit_test(&root, 1, 1) or { panic('expected hit') }
	assert hit.text == 'aa'
	hit2 := hit_test(&root, 3, 1) or { panic('expected hit') }
	assert hit2.text == 'bb'
	// padding area belongs to root itself
	root_hit := hit_test(&root, 9, 9) or { panic('expected hit') }
	assert root_hit.x == 0 && root_hit.text == ''
}

fn test_hit_test_outside_returns_none() {
	mut root := container_node(Layout{ direction: .column }, [leaf_node(2, 2)])
	layout_root(mut root, 10, 10)
	mut is_none := true
	if h := hit_test(&root, 20, 20) {
		is_none = false
		assert h.x == 0
	}
	assert is_none
	mut is_none_neg := true
	if h2 := hit_test(&root, -1, 0) {
		is_none_neg = false
		assert h2.x == 0
	}
	assert is_none_neg
}

fn test_text_node_intrinsic_width_counts_runes() {
	n := text_node('héllo')
	assert n.intrinsic_width == 5
	assert n.intrinsic_height == 1
}

fn test_gap_between_column_children() {
	mut root := container_node(Layout{
		direction: .column
		gap:       2
	}, [leaf_node(5, 1), leaf_node(5, 1), leaf_node(5, 1)])
	layout_root(mut root, 20, 10)
	assert root.children[0].y == 0
	assert root.children[1].y == 3
	assert root.children[2].y == 6
}

fn test_gap_counts_against_grow_leftover() {
	mut a := leaf_node(2, 1)
	a.layout.grow = 1
	mut b := leaf_node(2, 1)
	b.layout.grow = 1
	mut root := container_node(Layout{
		direction: .row
		gap:       2
	}, [a, b])
	layout_root(mut root, 10, 4)
	// used: 2+2+gap2 = 6; leftover 4 split evenly -> w=4 each, b at 4+2=6.
	assert root.children[0].w == 4
	assert root.children[1].w == 4
	assert root.children[1].x == 6
}

fn test_per_side_padding_offsets_content() {
	mut root := container_node(Layout{
		direction:    .column
		padding_top:  3
		padding_left: 2
	}, [leaf_node(3, 1)])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 2 && root.children[0].y == 3
}

fn test_per_side_padding_overrides_uniform() {
	mut root := container_node(Layout{
		direction:    .column
		padding:      5
		padding_left: 1
	}, [leaf_node(3, 1)])
	layout_root(mut root, 30, 20)
	// left = 1 (per-side), top = 5 (uniform fallback).
	assert root.children[0].x == 1 && root.children[0].y == 5
}

fn test_per_side_margin_offsets_child() {
	mut child := leaf_node(4, 2)
	child.layout.margin_left = 4
	child.layout.margin_top = 1
	mut root := container_node(Layout{ direction: .column }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 4 && root.children[0].y == 1
}

fn test_stretch_respects_per_side_cross_margins() {
	mut child := leaf_node(2, 1)
	child.layout.margin_top = 2
	child.layout.margin_bottom = 3
	mut root := container_node(Layout{
		direction: .row
		align:     .stretch
	}, [child])
	layout_root(mut root, 10, 10)
	assert root.children[0].y == 2
	assert root.children[0].h == 5
}

fn test_natural_size_with_gap_and_per_side_padding() {
	root := container_node(Layout{
		direction:      .row
		gap:            2
		padding_left:   2
		padding_right:  1
		padding_bottom: 3
	}, [leaf_node(3, 2), leaf_node(4, 1)])
	w, h := natural_size(root)
	// width: 3+4+gap2 + left2+right1 = 12; height: max(2,1) + bottom3 = 5.
	assert w == 12
	assert h == 5
}

fn test_uniform_padding_still_applies_all_sides() {
	l := Layout{ padding: 4 }
	assert l.pad_top() == 4 && l.pad_right() == 4
	assert l.pad_bottom() == 4 && l.pad_left() == 4
	l2 := Layout{
		padding:      4
		padding_top:  0
		margin:       2
		margin_right: 7
	}
	assert l2.pad_top() == 0
	assert l2.mar_right() == 7
	assert l2.mar_left() == 2
}

fn test_wrap_row_breaks_into_second_line() {
	mut root := container_node(Layout{
		direction: .row
		wrap:      true
	}, [leaf_node(8, 2), leaf_node(8, 2), leaf_node(8, 2)])
	layout_root(mut root, 20, 10)
	// 8+8 fits 20; third wraps below (line height 2).
	assert root.children[0].x == 0 && root.children[0].y == 0
	assert root.children[1].x == 8 && root.children[1].y == 0
	assert root.children[2].x == 0 && root.children[2].y == 2
}

fn test_wrap_row_gap_between_items_and_lines() {
	mut root := container_node(Layout{
		direction: .row
		wrap:      true
		gap:       1
	}, [leaf_node(8, 2), leaf_node(8, 2), leaf_node(8, 2)])
	layout_root(mut root, 20, 10)
	// 8+1+8=17 fits; third at y = line2 + gap1 = 3.
	assert root.children[1].x == 9 && root.children[1].y == 0
	assert root.children[2].x == 0 && root.children[2].y == 3
}

fn test_wrap_column_breaks_into_second_column() {
	mut root := container_node(Layout{
		direction: .column
		wrap:      true
	}, [leaf_node(3, 5), leaf_node(3, 5), leaf_node(3, 5)])
	layout_root(mut root, 10, 12)
	// 5+5 fits height 12; third wraps to x = 3 (first column width).
	assert root.children[1].y == 5 && root.children[1].x == 0
	assert root.children[2].x == 3 && root.children[2].y == 0
}

fn test_wrap_justify_center_per_line() {
	mut root := container_node(Layout{
		direction: .row
		wrap:      true
		justify:   .center
	}, [leaf_node(8, 1), leaf_node(8, 1), leaf_node(8, 1)])
	layout_root(mut root, 20, 10)
	// line1 leftover 4 -> offset 2; line2 leftover 12 -> offset 6.
	assert root.children[0].x == 2
	assert root.children[1].x == 10
	assert root.children[2].x == 6 && root.children[2].y == 1
}

fn test_wrap_grow_distributes_per_line() {
	mut a := leaf_node(8, 1)
	a.layout.grow = 1
	mut b := leaf_node(8, 1)
	b.layout.grow = 1
	mut c := leaf_node(8, 1)
	c.layout.grow = 1
	mut root := container_node(Layout{
		direction: .row
		wrap:      true
	}, [a, b, c])
	layout_root(mut root, 20, 10)
	// line1: leftover 4 split -> each 10 wide. line2: leftover 12 -> 20.
	assert root.children[0].w == 10
	assert root.children[1].w == 10 && root.children[1].x == 10
	assert root.children[2].w == 20 && root.children[2].y == 1
}

fn test_no_wrap_keeps_single_line_overflow() {
	mut root := container_node(Layout{ direction: .row }, [
		leaf_node(8, 2),
		leaf_node(8, 2),
		leaf_node(8, 2),
	])
	layout_root(mut root, 20, 10)
	// without wrap the third child simply overflows on the same line.
	assert root.children[2].x == 16 && root.children[2].y == 0
}

fn test_absolute_child_at_content_offset() {
	mut abs := leaf_node(3, 2)
	abs.layout.absolute = true
	abs.layout.offset_x = 5
	abs.layout.offset_y = 1
	mut root := container_node(Layout{
		direction: .row
		padding:   1
	}, [leaf_node(4, 2), abs])
	layout_root(mut root, 20, 10)
	// flow child at padded origin; absolute at origin + offset.
	assert root.children[0].x == 1 && root.children[0].y == 1
	assert root.children[1].x == 6 && root.children[1].y == 2
	assert root.children[1].w == 3 && root.children[1].h == 2
}

fn test_absolute_child_does_not_consume_flow_space() {
	mut abs := leaf_node(10, 10)
	abs.layout.absolute = true
	mut root := container_node(Layout{ direction: .row }, [
		abs,
		leaf_node(4, 1),
	])
	layout_root(mut root, 20, 10)
	assert root.children[1].x == 0 && root.children[1].y == 0
}

fn test_absolute_excluded_from_natural_size() {
	mut abs := leaf_node(10, 5)
	abs.layout.absolute = true
	root := container_node(Layout{ direction: .row }, [leaf_node(4, 1), abs])
	w, h := natural_size(root)
	assert w == 4 && h == 1
}

fn test_absolute_explicit_size_overrides_natural() {
	mut abs := leaf_node(2, 2)
	abs.layout.absolute = true
	abs.layout.offset_x = 3
	abs.layout.offset_y = 3
	abs.layout.width = 7
	abs.layout.height = 1
	mut root := container_node(Layout{ direction: .column }, [abs])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == 3 && root.children[0].y == 3
	assert root.children[0].w == 7 && root.children[0].h == 1
}

fn test_absolute_negative_offset_allowed() {
	mut abs := leaf_node(2, 2)
	abs.layout.absolute = true
	abs.layout.offset_x = -1
	mut root := container_node(Layout{ direction: .column }, [abs])
	layout_root(mut root, 20, 10)
	assert root.children[0].x == -1 && root.children[0].y == 0
}

fn test_wrap_skips_absolute_children_in_packing() {
	mut abs := leaf_node(8, 2)
	abs.layout.absolute = true
	mut root := container_node(Layout{
		direction: .row
		wrap:      true
	}, [leaf_node(8, 2), abs, leaf_node(8, 2), leaf_node(8, 2)])
	layout_root(mut root, 20, 10)
	// flow packing is 8+8 on line 1, third flow child wraps to line 2;
	// the absolute child sits at the origin regardless.
	assert root.children[2].x == 8 && root.children[2].y == 0
	assert root.children[3].x == 0 && root.children[3].y == 2
	assert root.children[1].x == 0 && root.children[1].y == 0
}

fn test_width_pct_of_parent_content() {
	mut child := leaf_node(2, 1)
	child.layout.width_pct = 50
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 5)
	assert root.children[0].w == 10
}

fn test_height_pct_cross_axis() {
	mut child := leaf_node(2, 1)
	child.layout.height_pct = 50
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].h == 5
}

fn test_pct_respects_padding() {
	mut child := leaf_node(2, 1)
	child.layout.width_pct = 50
	mut root := container_node(Layout{
		direction: .row
		padding:   2
	}, [child])
	layout_root(mut root, 20, 10)
	// content width = 20-4=16; 50% = 8, starting at x=2.
	assert root.children[0].w == 8 && root.children[0].x == 2
}

fn test_pct_ignored_by_natural_size() {
	mut child := leaf_node(3, 1)
	child.layout.width_pct = 50
	w, _ := natural_size(child)
	assert w == 3
}

fn test_shrink_distributes_overflow() {
	mut a := leaf_node(8, 1)
	a.layout.shrink = 1
	mut b := leaf_node(8, 1)
	b.layout.shrink = 1
	mut root := container_node(Layout{ direction: .row }, [a, b])
	layout_root(mut root, 10, 4)
	// deficit 6 split evenly: each 8-3=5 wide.
	assert root.children[0].w == 5
	assert root.children[1].w == 5 && root.children[1].x == 5
}

fn test_shrink_respects_min_width() {
	mut a := leaf_node(8, 1)
	a.layout.shrink = 1
	a.layout.min_width = 6
	mut b := leaf_node(8, 1)
	b.layout.shrink = 1
	mut root := container_node(Layout{ direction: .row }, [a, b])
	layout_root(mut root, 10, 4)
	// planned shrink 3 each; a is floored at 6 (only 2 removed), so the
	// remaining deficit 1 goes to b as well: 6 + 4 = 10 fits exactly.
	assert root.children[0].w == 6
	assert root.children[1].w == 4 && root.children[1].x == 6
}

fn test_no_shrink_keeps_overflow_without_shrinkers() {
	mut root := container_node(Layout{ direction: .row }, [
		leaf_node(8, 1),
		leaf_node(8, 1),
	])
	layout_root(mut root, 10, 4)
	assert root.children[0].w == 8
	assert root.children[1].w == 8 && root.children[1].x == 8
}

fn test_min_max_clamp_natural_size() {
	mut wide := leaf_node(10, 1)
	wide.layout.max_width = 4
	w, _ := natural_size(wide)
	assert w == 4
	mut narrow := leaf_node(2, 1)
	narrow.layout.min_width = 5
	w2, _ := natural_size(narrow)
	assert w2 == 5
	// min wins over max
	mut both := leaf_node(3, 1)
	both.layout.min_width = 6
	both.layout.max_width = 4
	w3, _ := natural_size(both)
	assert w3 == 6
}

fn test_absolute_pct_size() {
	mut abs := leaf_node(2, 2)
	abs.layout.absolute = true
	abs.layout.width_pct = 25
	abs.layout.height_pct = 50
	mut root := container_node(Layout{ direction: .column }, [abs])
	layout_root(mut root, 20, 10)
	assert root.children[0].w == 5 && root.children[0].h == 5
}

fn test_aspect_ratio_from_explicit_width() {
	mut child := leaf_node(0, 0)
	child.layout.width = 10
	child.layout.aspect_ratio = 2.0
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].w == 10 && root.children[0].h == 5
}

fn test_aspect_ratio_from_pct_height() {
	mut child := leaf_node(0, 0)
	child.layout.height_pct = 50
	child.layout.aspect_ratio = 2.0
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 10)
	// cross definite 5 -> width = 5*2 = 10.
	assert root.children[0].h == 5 && root.children[0].w == 10
}

fn test_aspect_ratio_ignored_when_both_definite() {
	mut child := leaf_node(0, 0)
	child.layout.width = 10
	child.layout.height = 3
	child.layout.aspect_ratio = 2.0
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].w == 10 && root.children[0].h == 3
}

fn test_aspect_ratio_in_natural_size() {
	mut leaf := leaf_node(0, 0)
	leaf.layout.width = 6
	leaf.layout.aspect_ratio = 3.0
	w, h := natural_size(leaf)
	assert w == 6 && h == 2
}

fn test_min_content_text_is_longest_word() {
	mut child := text_node('hello world foo')
	child.layout.width = sizing_min_content
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 50, 5)
	assert root.children[0].w == 5
}

fn test_max_content_text_is_natural_width() {
	mut child := text_node('hello world foo')
	child.layout.width = sizing_max_content
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 50, 5)
	assert root.children[0].w == 15
}

fn test_min_content_container_takes_max_child() {
	mut inner := container_node(Layout{ direction: .column }, [
		text_node('aa bb'),
		text_node('cccc'),
	])
	inner.layout.width = sizing_min_content
	mut root := container_node(Layout{ direction: .row }, [inner])
	layout_root(mut root, 50, 10)
	// min-content width = max(longest words 2, 4) = 4.
	assert root.children[0].w == 4
}

fn test_min_content_size_direct() {
	n := text_node('aa bbbb cc')
	w, h := min_content_size(n)
	assert w == 4 && h == 1
}

fn test_focusable_nodes_preorder() {
	mut a := text_node('a')
	a.focusable = true
	a.id = 'a'
	mut b := text_node('b')
	b.focusable = true
	b.id = 'b'
	inner := container_node(Layout{ direction: .column }, [b])
	mut root := container_node(Layout{ direction: .column }, [a, inner])
	nodes := focusable_nodes(&root)
	assert nodes.len == 2
	assert nodes[0].id == 'a'
	assert nodes[1].id == 'b'
}

fn test_find_by_id_preorder_and_missing() {
	mut inner := text_node('deep')
	inner.id = 'target'
	root := container_node(Layout{ direction: .column }, [
		container_node(Layout{ direction: .column }, [inner]),
	])
	found := find_by_id(&root, 'target') or { panic('expected') }
	assert found.text == 'deep'
	mut none_found := true
	if _ := find_by_id(&root, 'missing') {
		none_found = false
	}
	assert none_found
}

fn test_hit_id_finds_ancestor_id() {
	mut inner := text_node('deep')
	inner.id = ''
	mut mid := container_node(Layout{ direction: .column }, [inner])
	mid.id = 'scrollbox'
	mut root := container_node(Layout{ direction: .column }, [mid])
	layout_root(mut root, 10, 5)
	// deepest node has no id -> ancestor 'scrollbox' wins
	assert hit_id(&root, 0, 0) == 'scrollbox'
	// outside the tree -> ''
	assert hit_id(&root, 20, 20) == ''
	// deepest node's own id wins over ancestors
	mut inner2 := text_node('x')
	inner2.id = 'scrollbar'
	mut mid2 := container_node(Layout{ direction: .column }, [inner2])
	mid2.id = 'scrollbox'
	mut root2 := container_node(Layout{ direction: .column }, [mid2])
	layout_root(mut root2, 10, 5)
	assert hit_id(&root2, 0, 0) == 'scrollbar'
}

fn test_layout_root_zero_and_negative_size() {
	// Audit BK-1: zero/negative root sizes must not panic. Content
	// extents clamp to 0; a non-shrinkable child (shrink defaults
	// to 0) keeps its natural size and overflows, a shrinkable one
	// shrinks to 0.
	mut root := container_node(Layout{ direction: .row }, [leaf_node(4, 2)])
	layout_root(mut root, 0, 0)
	assert root.w == 0 && root.h == 0
	assert root.children[0].w == 4 && root.children[0].h == 2
	mut shrink_child := leaf_node(4, 2)
	shrink_child.layout.shrink = 1
	mut root2 := container_node(Layout{ direction: .row }, [shrink_child])
	layout_root(mut root2, 0, 0)
	assert root2.children[0].w == 0
	mut root3 := container_node(Layout{ direction: .row }, [leaf_node(4, 2)])
	layout_root(mut root3, -3, -2)
	assert root3.children[0].w == 4 && root3.children[0].h == 2
}

fn test_aspect_ratio_zero_is_ignored() {
	// Audit BK-4: all aspect derivations are guarded by
	// aspect_ratio > 0; 0.0 must behave exactly like unset.
	mut child := leaf_node(0, 0)
	child.layout.width = 10
	child.layout.aspect_ratio = 0.0
	mut root := container_node(Layout{ direction: .row }, [child])
	layout_root(mut root, 20, 10)
	assert root.children[0].w == 10 && root.children[0].h == 0
}

fn test_text_node_wide_intrinsic_width() {
	// Moved here from the lowlevel cellbuffer tests in the 1.0 split.
	assert text_node(rune(0x3042).str() + 'a').intrinsic_width == 3
	assert text_node('h' + rune(0xE9).str() + 'llo').intrinsic_width == 5
}

fn test_text_node_width_counts_graphemes() {
	// e + combining acute counts once; flag counts 2. (Moved here
	// from the lowlevel cellbuffer tests in the 1.0 split: text_node
	// is Stable layout API.)
	s := 'e' + rune(0x301).str() + rune(0x1F1EE).str() + rune(0x1F1E9).str()
	assert text_node(s).intrinsic_width == 3
}

fn test_natural_size_ignores_wrap() {
	root := container_node(Layout{
		direction: .row
		wrap:      true
	}, [leaf_node(8, 2), leaf_node(8, 2), leaf_node(8, 2)])
	w, h := natural_size(root)
	assert w == 24 && h == 2
}
