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

fn test_text_node_intrinsic_width_counts_runes() {
	n := text_node('héllo')
	assert n.intrinsic_width == 5
	assert n.intrinsic_height == 1
}
