module vtui

import term.ui as tui
import vtui.lowlevel as ll

fn test_progress_bar_fill() {
	assert progress_bar(10, 0.5).text == '[#####-----]'
	assert progress_bar(10, 0).text == '[----------]'
	assert progress_bar(10, 1).text == '[##########]'
	assert progress_bar(0, 0.5).text == '[]'
	assert progress_bar(10, 0.5).id == 'progress'
}

fn test_progress_bar_clamps_ratio() {
	assert progress_bar(4, 2.0).text == '[####]'
	assert progress_bar(4, -1.0).text == '[----]'
}

fn test_box_widget_paints_bg() {
	b := box(Layout{ direction: .column }, tui.Color{ r: 63, g: 81, b: 181 }, [
		text_node('isi'),
	])
	assert b.paint_bg
	assert b.bg == tui.Color{ r: 63, g: 81, b: 181 }
	assert b.children.len == 1
	assert b.children[0].text == 'isi'
}

fn test_list_node_marks_selected() {
	n := list_node(['satu', 'dua', 'tiga'], 1, 12)
	assert n.children.len == 3
	assert n.children[0].text == '  satu'
	assert n.children[1].text == '> dua'
	assert n.children[2].text == '  tiga'
	assert n.children[1].paint_bg
	assert !n.children[0].paint_bg
	assert n.children[1].id == 'item:1'
	assert n.children[0].id == 'item:0'
	assert n.layout.width == 12
}

fn test_list_handle_key_moves_and_clamps() {
	mut s := new_list_state(['a', 'b', 'c'])
	assert s.handle_key(.down)
	assert s.selected == 1
	assert s.handle_key(.j)
	assert s.selected == 2
	// at the bottom end: no change
	assert !s.handle_key(.down)
	assert s.selected == 2
	assert s.handle_key(.up)
	assert s.selected == 1
	assert s.handle_key(.k)
	assert s.selected == 0
	assert !s.handle_key(.up)
	assert s.selected == 0
	// other keys are ignored
	assert !s.handle_key(.a)
	assert s.selected == 0
}

fn test_list_empty_never_moves() {
	mut s := new_list_state([])
	assert !s.handle_key(.down)
	assert !s.handle_key(.up)
}

fn test_input_typing_inserts_at_cursor() {
	mut s := InputState{}
	assert s.handle_key(.null, 'halo')
	assert s.text == 'halo'
	assert s.cursor == 4
	s.cursor = 1
	assert s.handle_key(.null, 'X')
	assert s.text == 'hXalo'
	assert s.cursor == 2
}

fn test_input_backspace_and_delete() {
	mut s := InputState{
		text:   'abc'
		cursor: 2
	}
	assert s.handle_key(.backspace, '')
	assert s.text == 'ac'
	assert s.cursor == 1
	assert s.handle_key(.delete, '')
	assert s.text == 'a'
	assert s.cursor == 1
}

fn test_input_backspace_at_start_and_delete_at_end_noop() {
	mut s := InputState{
		text:   'ab'
		cursor: 0
	}
	assert !s.handle_key(.backspace, '')
	assert s.text == 'ab'
	s.cursor = 2
	assert !s.handle_key(.delete, '')
	assert s.text == 'ab'
}

fn test_input_cursor_movement_clamps() {
	mut s := InputState{
		text:   'ab'
		cursor: 0
	}
	assert !s.handle_key(.left, '')
	assert s.handle_key(.right, '')
	assert s.cursor == 1
	assert s.handle_key(.end, '')
	assert s.cursor == 2
	assert !s.handle_key(.right, '')
	assert s.handle_key(.home, '')
	assert s.cursor == 0
}

fn test_input_enter_consumed_without_change() {
	mut s := InputState{ text: 'ab', cursor: 1 }
	assert s.handle_key(.enter, '')
	assert s.text == 'ab'
	assert s.cursor == 1
}

fn test_input_ignores_control_runes() {
	mut s := InputState{}
	assert !s.handle_key(.null, '\x01')
	assert s.text == ''
}

fn test_input_display_shows_cursor() {
	assert input_node(InputState{ text: 'ab', cursor: 1 }).text == 'a_b'
	assert input_node(InputState{ text: 'ab', cursor: 0 }).text == '_ab'
	assert input_node(InputState{ text: 'ab', cursor: 2 }).text == 'ab_'
	assert input_node(InputState{}).text == '_'
}

fn test_list_window_range_centers_selection() {
	start, end := list_window_range(10, 5, 3)
	assert start == 4 && end == 7
	start2, end2 := list_window_range(10, 0, 3)
	assert start2 == 0 && end2 == 3
	start3, end3 := list_window_range(10, 9, 3)
	assert start3 == 7 && end3 == 10
}

fn test_list_window_range_fits_all_when_short() {
	start, end := list_window_range(2, 1, 5)
	assert start == 0 && end == 2
	start2, end2 := list_window_range(0, 0, 3)
	assert start2 == 0 && end2 == 0
}

fn test_list_node_window_shows_slice_with_marker() {
	items := ['a', 'b', 'c', 'd', 'e']
	n := list_node_window(items, 3, 12, 3)
	assert n.children.len == 3
	assert n.children[0].text == '  c'
	assert n.children[1].text == '> d'
	assert n.children[2].text == '  e'
	assert n.children[1].paint_bg
}

fn test_input_node_width_keeps_cursor_visible_at_end() {
	n := input_node_width(InputState{ text: 'abcdefghij', cursor: 10 }, 4)
	assert n.text == 'hij_'
}

fn test_input_node_width_cursor_at_start() {
	n := input_node_width(InputState{ text: 'abcdefghij', cursor: 0 }, 4)
	assert n.text == '_abc'
}

fn test_input_node_width_cursor_in_middle() {
	n := input_node_width(InputState{ text: 'abcdefghij', cursor: 5 }, 4)
	assert n.text == 'cde_'
}

fn test_input_node_width_short_text_unchanged() {
	n := input_node_width(InputState{ text: 'ab', cursor: 1 }, 10)
	assert n.text == 'a_b'
}

fn test_wrapped_text_word_wrap() {
	n := wrapped_text_node('hello world foo', 5)
	assert n.children.len == 3
	assert n.children[0].text == 'hello'
	assert n.children[1].text == 'world'
	assert n.children[2].text == 'foo'
}

fn test_wrapped_text_greedy_lines() {
	n := wrapped_text_node('aa bb cc', 5)
	assert n.children.len == 2
	assert n.children[0].text == 'aa bb'
	assert n.children[1].text == 'cc'
}

fn test_wrapped_text_hard_breaks_long_word() {
	n := wrapped_text_node('abcdefgh', 3)
	assert n.children.len == 3
	assert n.children[0].text == 'abc'
	assert n.children[1].text == 'def'
	assert n.children[2].text == 'gh'
}

fn test_wrapped_text_wide_runes_by_columns() {
	n := wrapped_text_node('あいあい', 4)
	assert n.children.len == 2
	assert n.children[0].text == 'あい'
	assert n.children[1].text == 'あい'
}

fn test_paint_focus_ring_border() {
	// Ring expands one cell outside the child rect (child at
	// (1,1) size 10x1 inside the padded root), so the child's own
	// content row stays visible between the border rows.
	mut child := box(Layout{ direction: .column }, tui.Color{ r: 63, g: 81, b: 181 }, [
		text_node('hi'),
	])
	child.ring = true
	child.layout.width = 10
	mut root := container_node(Layout{ direction: .column, padding: 1 }, [child])
	layout_root(mut root, 12, 6)
	mut b := ll.new_cell_buffer(12, 6)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).ch == '+'
	assert b.get_cell(11, 0).ch == '+'
	assert b.get_cell(0, 2).ch == '+'
	assert b.get_cell(11, 2).ch == '+'
	assert b.get_cell(5, 0).ch == '-'
	assert b.get_cell(5, 2).ch == '-'
	assert b.get_cell(0, 1).ch == '|'
	assert b.get_cell(11, 1).ch == '|'
	// content row preserved under the expanded ring
	assert b.get_cell(1, 1).ch == 'h'
}

fn test_paint_no_ring_by_default() {
	mut root := box(Layout{
		direction: .column
		padding:   1
	}, tui.Color{ r: 63, g: 81, b: 181 }, [
		text_node('hi'),
	])
	layout_root(mut root, 10, 5)
	mut b := ll.new_cell_buffer(10, 5)
	paint_node(mut b, root, tui.Color{})
	// text starts at padded (1,1); corners stay plain bg spaces.
	assert b.get_cell(1, 1).ch == 'h'
	assert b.get_cell(0, 0).ch == ' '
}

fn test_input_backspace_removes_whole_combining_cluster() {
	mut s := InputState{ text: 'éx', cursor: 2 }
	assert s.handle_key(.backspace, '')
	// one backspace removes 'x'? no: cursor 2 is after x cluster;
	// first delete x, then the whole e+combining cluster.
	assert s.text == 'é'
	assert s.handle_key(.backspace, '')
	assert s.text == ''
	assert s.cursor == 0
}

fn test_input_cursor_moves_by_grapheme_not_rune() {
	mut s := InputState{ text: 'a👨‍👩‍👧b', cursor: 3 }
	assert s.handle_key(.left, '')
	assert s.cursor == 2
	assert s.handle_key(.left, '')
	assert s.cursor == 1
	// display puts '_' before the family cluster, never inside it
	assert input_node(s).text == 'a_👨‍👩‍👧b'
	assert s.handle_key(.backspace, '')
	assert s.text == '👨‍👩‍👧b'
}

fn test_input_insert_combining_mark_merges_visually() {
	mut s := InputState{ text: 'e', cursor: 1 }
	assert s.handle_key(.null, '́')
	assert s.text == 'é'
	// display clamps cursor to the single recomputed cluster
	assert input_node(s).text == 'é_'
}

fn test_input_node_width_wide_graphemes_cursor_visible() {
	n := input_node_width(InputState{ text: 'あいうえお', cursor: 5 }, 4)
	assert n.text == 'お_'
}

fn test_input_and_list_nodes_are_focusable() {
	assert input_node(InputState{}).focusable
	assert input_node(InputState{}).id == 'input'
	assert input_node_width(InputState{ text: 'abcdefghijklmnopqrst', cursor: 20 }, 5).focusable
	ln := list_node(['a'], 0, 10)
	assert ln.focusable && ln.id == 'list'
	lw := list_node_window(['a'], 0, 10, 3)
	assert lw.focusable && lw.id == 'list'
}

fn test_focus_state_cycles_and_wraps() {
	mut root := container_node(Layout{ direction: .column }, [
		input_node(InputState{}),
		list_node(['x'], 0, 10),
	])
	layout_root(mut root, 20, 10)
	mut f := FocusState{}
	cur := f.current(&root) or { panic('expected focus') }
	assert cur.id == 'input'
	nxt := f.next(&root) or { panic('expected focus') }
	assert nxt.id == 'list'
	// wraps back to the first
	nxt2 := f.next(&root) or { panic('expected focus') }
	assert nxt2.id == 'input'
	// prev wraps to the last
	prv := f.prev(&root) or { panic('expected focus') }
	assert prv.id == 'list'
}

fn test_focus_state_no_focusables() {
	root := container_node(Layout{ direction: .column }, [text_node('x')])
	mut f := FocusState{}
	if _ := f.current(&root) {
		assert false
	}
	if _ := f.next(&root) {
		assert false
	}
	if _ := f.prev(&root) {
		assert false
	}
}

fn test_focus_state_clamps_shrunk_tree() {
	mut root := container_node(Layout{ direction: .column }, [
		input_node(InputState{}),
		list_node(['x'], 0, 10),
	])
	mut f := FocusState{ index: 9 }
	cur := f.current(&root) or { panic('expected focus') }
	assert cur.id == 'list'
	assert f.index == 1
}

fn test_input_cursor_screen_pos_after_wide_grapheme() {
	st := InputState{ text: 'a👨‍👩‍👧b', cursor: 2 }
	mut root := container_node(Layout{
		direction: .column
		padding:   1
	}, [input_node(st)])
	layout_root(mut root, 20, 5)
	x, y := input_cursor_screen_pos(&root, st)
	// input node at padded (1,1); clusters before cursor: 'a'(1) + family(2)
	assert x == 4 && y == 1
}

fn test_input_cursor_screen_pos_no_input_node() {
	root := text_node('plain')
	x, y := input_cursor_screen_pos(&root, InputState{})
	assert x == 0 && y == 0
}

fn test_paint_node_applies_text_attributes() {
	mut n := text_node('hi')
	n.italic = true
	n.underline = true
	mut root := container_node(Layout{ direction: .column }, [n])
	layout_root(mut root, 10, 3)
	mut b := ll.new_cell_buffer(10, 3)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).italic && b.get_cell(0, 0).underline
	assert b.get_cell(1, 0).italic && !b.get_cell(1, 0).bold
	assert !b.get_cell(2, 0).italic
}

fn test_span_node_intrinsic_width_sums_graphemes() {
	n := span_node([
		Span{ text: 'ab' },
		Span{ text: 'あc' },
	])
	assert n.intrinsic_width == 5
	assert n.intrinsic_height == 1
}

fn test_paint_spans_styles_per_segment() {
	red := tui.Color{ r: 255, g: 0, b: 0 }
	blue := tui.Color{ r: 0, g: 0, b: 255 }
	mut root := span_node([
		Span{
			text:   'ab'
			fg:     red
			has_fg: true
			bold:   true
		},
		Span{
			text:   'c'
			bg:     blue
			has_bg: true
			italic: true
		},
	])
	root.fg = tui.Color{ r: 255, g: 255, b: 255 }
	layout_root(mut root, 10, 3)
	mut b := ll.new_cell_buffer(10, 3)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).ch == 'a' && b.get_cell(0, 0).fg == red && b.get_cell(0, 0).bold
	assert b.get_cell(1, 0).ch == 'b' && b.get_cell(1, 0).fg == red
	c := b.get_cell(2, 0)
	assert c.ch == 'c' && c.bg == blue && c.italic && !c.bold
	// span without has_fg inherits node fg
	assert b.get_cell(2, 0).fg == tui.Color{ r: 255, g: 255, b: 255 }
}

fn test_paint_spans_node_attrs_are_additive() {
	mut root := span_node([
		Span{ text: 'x' },
	])
	root.underline = true
	layout_root(mut root, 10, 3)
	mut b := ll.new_cell_buffer(10, 3)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).underline
}

fn test_text_align_center_and_right() {
	mut centered := text_node('hi')
	centered.text_align = .center
	centered.layout.width = 10
	mut root := box(Layout{ direction: .column }, tui.Color{}, [centered])
	layout_root(mut root, 10, 3)
	mut b := ll.new_cell_buffer(10, 3)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(4, 0).ch == 'h' && b.get_cell(5, 0).ch == 'i'

	mut right := text_node('hi')
	right.text_align = .right
	right.layout.width = 10
	mut root2 := box(Layout{ direction: .column }, tui.Color{}, [right])
	layout_root(mut root2, 10, 3)
	mut b2 := ll.new_cell_buffer(10, 3)
	paint_node(mut b2, root2, tui.Color{})
	assert b2.get_cell(8, 0).ch == 'h' && b2.get_cell(9, 0).ch == 'i'
}

fn test_textarea_typing_and_enter_split() {
	mut s := TextareaState{}
	assert s.handle_key(.null, 'hello')
	assert s.text == 'hello' && s.cursor_line == 0 && s.cursor_col == 5
	assert s.handle_key(.enter, '')
	assert s.text == 'hello\n'
	assert s.cursor_line == 1 && s.cursor_col == 0
	assert s.handle_key(.null, 'world')
	assert s.text == 'hello\nworld'
}

fn test_textarea_backspace_merges_lines_at_start() {
	mut s := TextareaState{ text: 'ab\ncd', cursor_line: 1, cursor_col: 0 }
	assert s.handle_key(.backspace, '')
	assert s.text == 'abcd'
	assert s.cursor_line == 0 && s.cursor_col == 2
	assert s.handle_key(.backspace, '')
	// cursor was after 'ab': deletes 'b'
	assert s.text == 'acd' && s.cursor_col == 1
}

fn test_textarea_up_down_clamp_column() {
	mut s := TextareaState{ text: 'abcd\nx\nwxyz', cursor_line: 0, cursor_col: 4 }
	assert s.handle_key(.down, '')
	assert s.cursor_line == 1 && s.cursor_col == 1
	assert s.handle_key(.down, '')
	assert s.cursor_line == 2 && s.cursor_col == 1
	assert !s.handle_key(.down, '')
	assert s.handle_key(.up, '')
	assert s.cursor_line == 1 && s.cursor_col == 1
}

fn test_textarea_left_right_wrap_lines() {
	mut s := TextareaState{ text: 'ab\ncd', cursor_line: 1, cursor_col: 0 }
	assert s.handle_key(.left, '')
	assert s.cursor_line == 0 && s.cursor_col == 2
	assert s.handle_key(.right, '')
	assert s.cursor_line == 1 && s.cursor_col == 0
}

fn test_textarea_delete_at_line_end_merges_next() {
	mut s := TextareaState{ text: 'ab\ncd', cursor_line: 0, cursor_col: 2 }
	assert s.handle_key(.delete, '')
	assert s.text == 'abcd'
	assert s.cursor_line == 0 && s.cursor_col == 2
}

fn test_textarea_paste_multiline_chunk() {
	mut s := TextareaState{ text: 'x', cursor_col: 1 }
	assert s.handle_key(.null, 'ab\ncd\nef')
	assert s.text == 'xab\ncd\nef'
	assert s.cursor_line == 2 && s.cursor_col == 2
}

fn test_textarea_backspace_deletes_whole_grapheme() {
	mut s := TextareaState{ text: 'a👨‍👩‍👧b', cursor_line: 0, cursor_col: 2 }
	assert s.handle_key(.backspace, '')
	assert s.text == 'ab'
	assert s.cursor_col == 1
}

fn test_textarea_node_window_keeps_cursor_visible() {
	st := TextareaState{
		text:        'l0\nl1\nl2\nl3\nl4\nl5\nl6\nl7\nl8\nl9'
		cursor_line: 9
		cursor_col:  2
	}
	n := textarea_node(st, 10, 3)
	assert n.children.len == 3
	assert n.children[0].text == 'l7'
	assert n.children[2].text == 'l9_'
	assert n.focusable && n.id == 'textarea'
	assert n.layout.width == 10 && n.layout.height == 3
}

fn test_textarea_cursor_screen_pos() {
	st := TextareaState{ text: 'ab\ncd', cursor_line: 1, cursor_col: 1 }
	mut root := textarea_node(st, 10, 2)
	layout_root(mut root, 10, 2)
	x, y := textarea_cursor_screen_pos(&root, st)
	assert x == 1 && y == 1
}

fn test_scrollbar_geometry_cases() {
	s, l := scrollbar_geometry(10, 4, 0)
	assert s == 0 && l == 1
	s2, l2 := scrollbar_geometry(10, 4, 6)
	assert s2 == 3 && l2 == 1
	s3, l3 := scrollbar_geometry(3, 4, 0)
	assert s3 == 0 && l3 == 4
	s4, l4 := scrollbar_geometry(100, 10, 45)
	// thumb_len = 10*10/100 = 1; start = 9*45/90 = 4
	assert s4 == 4 && l4 == 1
}

fn test_scroll_by_clamps_and_reports() {
	mut s := ScrollState{}
	assert s.scroll_by(0, 3, 10, 10, 10, 4)
	assert s.offset_y == 3
	assert s.scroll_by(0, 99, 10, 10, 10, 4)
	assert s.offset_y == 6
	assert !s.scroll_by(0, 1, 10, 10, 10, 4)
	assert s.scroll_by(0, -99, 10, 10, 10, 4)
	assert s.offset_y == 0
	assert !s.scroll_by(-1, 0, 10, 10, 10, 4)
}

fn test_scroll_handle_wheel_directions() {
	mut s := ScrollState{}
	assert s.handle_wheel(&tui.Event{ typ: .mouse_scroll, direction: .down }, 0, 20, 0, 5)
	assert s.offset_y == 3
	assert s.handle_wheel(&tui.Event{ typ: .mouse_scroll, direction: .up }, 0, 20, 0, 5)
	assert s.offset_y == 0
	assert !s.handle_wheel(&tui.Event{ typ: .mouse_scroll, direction: .unknown }, 0, 20, 0, 5)
}

fn test_scrollbox_paint_clips_and_offsets() {
	st := ScrollState{ offset_y: 1 }
	lines := ['aaaa', 'bbbb', 'cccc', 'dddd']
	mut rows := []Node{}
	for line in lines {
		rows << text_node(line)
	}
	mut root := scrollbox_node(rows, 4, 2, st, 4, 4)
	assert root.clip && root.id == 'scrollbox' && root.focusable
	layout_root(mut root, 4, 2)
	mut b := ll.new_cell_buffer(6, 4)
	paint_node(mut b, root, tui.Color{})
	// visible window: lines 1..3 (bbbb, cccc), column 3 is scrollbar
	assert b.get_cell(0, 0).ch == 'b'
	assert b.get_cell(0, 1).ch == 'c'
	// clipped: below the box nothing of the content was painted
	assert b.get_cell(0, 2).ch == ' '
	assert b.get_cell(0, 3).ch == ' '
}

fn test_scrollbox_clips_wide_content_at_edge() {
	st := ScrollState{}
	mut root := scrollbox_node([text_node('abcdefgh')], 4, 1, st, 8, 1)
	layout_root(mut root, 4, 1)
	mut b := ll.new_cell_buffer(6, 2)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).ch == 'a'
	assert b.get_cell(2, 0).ch == 'c'
	// x=3 is the scrollbar column; x=4 stays blank (content clipped)
	assert b.get_cell(4, 0).ch == ' '
}

fn test_focus_state_handle_key_tab_and_shift_tab() {
	mut root := container_node(Layout{ direction: .column }, [
		input_node(InputState{}),
		list_node(['x'], 0, 10),
	])
	layout_root(mut root, 20, 10)
	mut f := FocusState{}
	tab := tui.Event{ typ: .key_down, code: .tab }
	node := f.handle_key(&root, &tab) or { panic('expected focus') }
	assert node.id == 'list'
	mut mods := unsafe { tui.Modifiers(0) }
	mods.set(.shift)
	shift_tab := tui.Event{ typ: .key_down, code: .tab, modifiers: mods }
	node2 := f.handle_key(&root, &shift_tab) or { panic('expected focus') }
	assert node2.id == 'input'
	// non-tab key is not consumed
	other := tui.Event{ typ: .key_down, code: .a }
	mut consumed := true
	if _ := f.handle_key(&root, &other) {
		consumed = consumed
	} else {
		consumed = false
	}
	assert !consumed
}

fn test_input_word_operations() {
	mut s := InputState{ text: 'foo bar baz', cursor: 11 }
	assert s.handle_key_ex(.left, '', true, false)
	assert s.cursor == 8
	assert s.handle_key_ex(.w, '', true, false)
	// cursor was at start of 'baz' (8); word-back deletes 'bar ' (4..8)
	assert s.text == 'foo baz' && s.cursor == 4
	assert s.handle_key_ex(.u, '', true, false)
	assert s.text == 'baz' && s.cursor == 0
	mut s2 := InputState{ text: 'one two', cursor: 0 }
	assert s2.handle_key_ex(.right, '', true, false)
	assert s2.cursor == 3
	assert s2.handle_key_ex(.a, '', true, false)
	assert s2.cursor == 0
	assert s2.handle_key_ex(.e, '', true, false)
	assert s2.cursor == 7
	// alt+b behaves like word-left
	assert s2.handle_key_ex(.b, '', false, true)
	assert s2.cursor == 4
}

fn test_textarea_word_operations() {
	mut s := TextareaState{ text: 'foo bar\nbaz qux', cursor_line: 0, cursor_col: 7 }
	assert s.handle_key_ex(.w, '', true, false)
	assert s.text == 'foo \nbaz qux' && s.cursor_col == 4
	// already at line end: word-right cannot move
	assert !s.handle_key_ex(.right, '', true, false)
	assert s.cursor_col == 4
	assert s.handle_key_ex(.u, '', true, false)
	assert s.text == '\nbaz qux' && s.cursor_col == 0
}

fn test_scroll_drag_thumb_to_bottom() {
	// box at (10,5), viewport 4 high, content 10 high, track at x=13
	mut s := ScrollState{}
	grab := tui.Event{ typ: .mouse_down, x: 13, y: 5, button: .left }
	assert s.handle_mouse(&grab, 10, 5, 0, 10, 4, 4)
	assert s.dragging
	drag := tui.Event{ typ: .mouse_drag, x: 13, y: 9, button: .left }
	assert s.handle_mouse(&drag, 10, 5, 0, 10, 4, 4)
	// rel row 3, thumb_len 1 -> offset = 3 * 6 / 3 = 6 (max)
	assert s.offset_y == 6
	up := tui.Event{ typ: .mouse_up, x: 13, y: 9, button: .left }
	assert s.handle_mouse(&up, 10, 5, 0, 10, 4, 4)
	assert !s.dragging
}

fn test_scroll_track_click_pages() {
	mut s := ScrollState{ offset_y: 3 }
	// thumb at offset 3: geometry(10,4,3) -> start = 3*3/6 = 1, len 1
	click_below := tui.Event{ typ: .mouse_down, x: 13, y: 8, button: .left }
	assert s.handle_mouse(&click_below, 10, 5, 0, 10, 4, 4)
	assert s.offset_y == 6
	click_above := tui.Event{ typ: .mouse_down, x: 13, y: 5, button: .left }
	assert s.handle_mouse(&click_above, 10, 5, 0, 10, 4, 4)
	assert s.offset_y == 2
}

fn test_scroll_drag_without_grab_does_nothing() {
	mut s := ScrollState{}
	drag := tui.Event{ typ: .mouse_drag, x: 13, y: 8, button: .left }
	assert !s.handle_mouse(&drag, 10, 5, 0, 10, 4, 4)
	assert s.offset_y == 0 && !s.dragging
}

fn test_scrollbox_paint_shows_thumb_at_bottom() {
	st := ScrollState{ offset_y: 6 }
	mut rows := []Node{}
	for i in 0 .. 10 {
		rows << text_node('line${i}')
	}
	mut root := scrollbox_node(rows, 8, 4, st, 8, 10)
	layout_root(mut root, 8, 4)
	mut b := ll.new_cell_buffer(8, 4)
	paint_node(mut b, root, tui.Color{})
	// content scrolled to max: last visible row is line9 at row 3
	assert b.get_cell(0, 3).ch == 'l'
	// scrollbar thumb (len 1) sits at the bottom track cell
	assert b.get_cell(7, 3).ch == '█'
	assert b.get_cell(7, 0).ch == '│'
}

fn test_slider_clamps_and_snaps() {
	mut s := new_slider_state(0, 1, 0.25, 0.3)
	// 0.3 snaps to nearest 0.25 grid point = 0.25
	assert s.value == 0.25
	assert s.set_value(0.9)
	assert s.value == 1.0
	assert !s.set_value(2.0)
	assert s.set_value(-5)
	assert s.value == 0.0
}

fn test_slider_ratio_and_keys() {
	mut s := new_slider_state(10, 20, 1, 15)
	assert s.ratio() == 0.5
	assert s.handle_key(.right)
	assert s.value == 16
	assert s.handle_key(.page_down)
	assert s.value == 15
	assert s.handle_key(.end)
	assert s.value == 20
	assert !s.handle_key(.right)
	assert s.handle_key(.home)
	assert s.value == 10
	assert !s.handle_key(.left)
}

fn test_slider_continuous_step_zero() {
	mut s := new_slider_state(0, 100, 0, 50)
	assert s.handle_key(.right)
	// effective step = span/100 = 1
	assert s.value == 51
}

fn test_slider_mouse_sets_by_column() {
	mut s := new_slider_state(0, 100, 0, 0)
	// track: box_x=10, width=22 (20 inner cells); x=20 -> rel 9 -> 45
	ev := tui.Event{ typ: .mouse_down, x: 20, y: 0, button: .left }
	assert s.handle_mouse(&ev, 10, 22)
	assert s.value == 45
	ev2 := tui.Event{ typ: .mouse_drag, x: 5, y: 0, button: .left }
	assert s.handle_mouse(&ev2, 10, 22)
	assert s.value == 0
}

fn test_slider_node_focusable_with_bar() {
	s := new_slider_state(0, 1, 0, 0.5)
	n := slider_node(s, 12)
	assert n.id == 'slider' && n.focusable
	assert n.text == '[#####-----]'
}

fn test_table_structure_header_separator_rows() {
	n := table_node(['Name', 'Age'], [['Alif', '30'], ['Bo', '7']], [6, 4])
	assert n.id == 'table'
	// header + separator + 2 rows
	assert n.children.len == 4
	assert n.children[0].children[0].bold
	assert n.children[0].children[0].text == 'Name'
	assert n.children[1].text == '───────────'
	assert n.children[2].children[1].text == '30'
}

fn test_table_paint_positions() {
	mut root := table_node(['Name', 'Age'], [['Alif', '30']], [6, 4])
	layout_root(mut root, 11, 3)
	mut b := ll.new_cell_buffer(11, 3)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).ch == 'N' && b.get_cell(0, 0).bold
	// second column starts after width 6 + gap 1
	assert b.get_cell(7, 0).ch == 'A'
	assert b.get_cell(0, 1).ch == '─'
	assert b.get_cell(0, 2).ch == 'A' && b.get_cell(7, 2).ch == '3'
}

fn test_table_auto_column_widths() {
	n := table_node(['a', 'bb'], [['ccc', 'd']], [])
	// col widths from widest cells: [3, 2]
	assert n.children[0].children[0].layout.width == 3
	assert n.children[0].children[1].layout.width == 2
}

fn test_table_truncates_wide_graphemes_whole() {
	n := table_node(['あいう'], [['x']], [3])
	assert n.children[0].children[0].text == 'あ'
}

fn test_table_missing_and_extra_cells() {
	n := table_node(['a', 'b'], [['only'], ['x', 'y', 'z']], [])
	assert n.children[2].children[1].text == ''
	assert n.children[3].children.len == 2
}

fn test_spinner_advances_and_wraps() {
	mut s := SpinnerState{ frames: ['a', 'b', 'c'] }
	assert s.current() == 'a'
	assert s.advance() == 'b'
	assert s.advance() == 'c'
	assert s.advance() == 'a'
	assert s.frame == 0
}

fn test_spinner_inactive_is_empty() {
	mut s := new_spinner()
	s.active = false
	assert s.current() == ''
	assert s.advance() == ''
	assert s.frame == 0
}

fn test_spinner_default_frames_node() {
	s := new_spinner()
	n := spinner_node(s, 'loading')
	assert n.id == 'spinner'
	assert n.text == '⠋ loading'
	assert spinner_node(SpinnerState{ active: false }, 'done').text == 'done'
}

fn test_tabs_handle_key_wraps() {
	mut t := new_tabs_state(['One', 'Two', 'Three'])
	assert t.handle_key(.right)
	assert t.selected == 1
	assert t.handle_key(.l)
	assert t.selected == 2
	assert t.handle_key(.right)
	assert t.selected == 0
	assert t.handle_key(.left)
	assert t.selected == 2
	assert t.handle_key(.h)
	assert t.selected == 1
	assert !t.handle_key(.a)
	assert t.selected == 1
}

fn test_tabs_set_selected_clamps() {
	mut t := new_tabs_state(['a', 'b'])
	assert t.set_selected(99)
	assert t.selected == 1
	assert !t.set_selected(99)
	assert t.set_selected(-3)
	assert t.selected == 0
	mut empty := new_tabs_state([])
	assert !empty.set_selected(0)
	assert !empty.handle_key(.right)
}

fn test_tabs_node_marks_selected() {
	t := TabsState{ labels: ['One', 'Two'], selected: 1 }
	n := tabs_node(t)
	assert n.id == 'tabs' && n.focusable
	assert n.children.len == 2
	assert n.children[1].bold && n.children[1].paint_bg
	assert n.children[1].id == 'tab:1'
	assert !n.children[0].bold
	assert n.children[0].fg == tui.Color{ r: 170, g: 170, b: 170 }
}

fn test_theme_defaults_and_light_variant() {
	d := default_theme()
	assert d.fg == tui.Color{ r: 255, g: 255, b: 255 }
	assert d.accent == tui.Color{ r: 63, g: 81, b: 181 }
	assert d.dim_fg == tui.Color{ r: 170, g: 170, b: 170 }
	l := light_theme()
	assert l.bg == tui.Color{ r: 245, g: 245, b: 245 }
	assert l.fg.r < l.accent_fg.r
	assert l.border.r == 150
}

fn test_list_node_t_uses_theme_colors() {
	theme := Theme{
		accent:    tui.Color{ r: 200, g: 0, b: 0 }
		accent_fg: tui.Color{ r: 255, g: 255, b: 200 }
		dim_fg:    tui.Color{ r: 90, g: 90, b: 90 }
	}
	n := list_node_t(['a', 'b'], 1, 10, theme)
	assert n.children[1].bg == theme.accent
	assert n.children[1].fg == theme.accent_fg
	assert n.children[0].fg == theme.dim_fg
	w := list_node_window_t(['a', 'b', 'c'], 0, 10, 2, theme)
	assert w.children[0].bg == theme.accent
}

fn test_tabs_node_t_uses_theme_colors() {
	theme := Theme{
		accent:    tui.Color{ r: 0, g: 180, b: 0 }
		accent_fg: tui.Color{ r: 10, g: 10, b: 10 }
		dim_fg:    tui.Color{ r: 80, g: 80, b: 80 }
	}
	n := tabs_node_t(TabsState{ labels: ['x', 'y'], selected: 0 }, theme)
	assert n.children[0].bg == theme.accent
	assert n.children[0].fg == theme.accent_fg
	assert n.children[1].fg == theme.dim_fg
}

fn test_paint_ring_direct() {
	// One-row node (like a tab strip): the ring expands outside
	// the rect, so the content row itself must survive untouched.
	mut n := text_node('hi')
	n.x = 2
	n.y = 1
	n.w = 6
	n.h = 1
	mut b := ll.new_cell_buffer(12, 5)
	b.set_cell(3, 1, Cell{ ch: 'X' })
	paint_ring(mut b, n, tui.Color{ r: 63, g: 81, b: 181 })
	// expanded corners/edges
	assert b.get_cell(1, 0).ch == '+'
	assert b.get_cell(8, 0).ch == '+'
	assert b.get_cell(1, 2).ch == '+'
	assert b.get_cell(8, 2).ch == '+'
	assert b.get_cell(4, 0).ch == '-'
	assert b.get_cell(4, 2).ch == '-'
	assert b.get_cell(1, 1).ch == '|'
	assert b.get_cell(8, 1).ch == '|'
	// content row preserved
	assert b.get_cell(3, 1).ch == 'X'
}

fn test_selection_drag_and_text_extraction() {
	mut s := SelectionState{}
	down := tui.Event{ typ: .mouse_down, x: 1, y: 0, button: .left }
	assert s.handle_mouse(&down)
	assert s.has && s.selecting
	drag := tui.Event{ typ: .mouse_drag, x: 3, y: 1, button: .left }
	assert s.handle_mouse(&drag)
	up := tui.Event{ typ: .mouse_up, x: 3, y: 1, button: .left }
	assert s.handle_mouse(&up)
	assert !s.selecting && s.has
	x0, y0, x1, y1 := s.rect()
	assert x0 == 1 && y0 == 0 && x1 == 4 && y1 == 2
	mut b := ll.new_cell_buffer(6, 3)
	b.set_text(0, 0, 'hello', tui.Color{ r: 255, g: 255, b: 255 }, tui.Color{})
	b.set_text(0, 1, 'world', tui.Color{ r: 255, g: 255, b: 255 }, tui.Color{})
	assert s.text(b) == 'ell\norl'
}

fn test_selection_reverse_drag_normalizes() {
	mut s := SelectionState{}
	s.handle_mouse(&tui.Event{ typ: .mouse_down, x: 4, y: 2, button: .left })
	s.handle_mouse(&tui.Event{ typ: .mouse_drag, x: 1, y: 0, button: .left })
	x0, y0, x1, y1 := s.rect()
	assert x0 == 1 && y0 == 0 && x1 == 5 && y1 == 3
}

fn test_selection_empty_text() {
	s := SelectionState{}
	mut b := ll.new_cell_buffer(4, 2)
	b.set_text(0, 0, 'hi', tui.Color{ r: 255, g: 255, b: 255 }, tui.Color{})
	assert s.text(b) == ''
}

fn test_paint_span_sets_cell_link() {
	mut root := span_node([
		Span{ text: 'go ' },
		Span{
			text: 'docs'
			link: 'https://example.com'
		},
	])
	layout_root(mut root, 10, 2)
	mut b := ll.new_cell_buffer(10, 2)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).link == ''
	assert b.get_cell(3, 0).ch == 'd' && b.get_cell(3, 0).link == 'https://example.com'
	assert b.get_cell(6, 0).link == 'https://example.com'
	assert b.get_cell(7, 0).link == ''
}

fn test_scrollbar_geometry_zero_view_is_zero() {
	// Audit BK-1: zero/negative view or content must not divide by 0.
	s0, l0 := scrollbar_geometry(0, 0, 0)
	assert s0 == 0 && l0 == 0
	s1, l1 := scrollbar_geometry(10, 0, 0)
	assert s1 == 0 && l1 == 0
	s2, l2 := scrollbar_geometry(0, 5, 0)
	assert s2 == 0 && l2 == 5
}

fn test_wrapped_text_empty_is_one_line() {
	n := wrapped_text_node('', 5)
	assert n.children.len == 1
	assert n.children[0].text == ''
}

fn test_sparkline_shapes_and_width() {
	empty := sparkline_node([], 4)
	assert empty.spans[0].text == '    '
	up := sparkline_node([0.0, 10.0], 2)
	assert up.spans[0].text == '▁█'
	flat := sparkline_node([5.0, 5.0, 5.0], 3)
	assert flat.spans[0].text == '▄▄▄'
	assert sparkline_node([1.0, 2.0, 3.0], 6).spans[0].text.runes().len == 6
	assert sparkline_node_t([1.0, 2.0], 2, light_theme()).id == 'sparkline'
}

fn test_chart_braille_rows() {
	n := chart_node([0.0, 10.0], 10, 4)
	assert n.children.len == 4
	assert n.id == 'chart'
	// ascending series: top row has a dot at the right edge,
	// bottom row at the left edge
	assert n.children[0].spans[0].text.runes().last() != ` `
	assert n.children[3].spans[0].text.runes()[0] != ` `
	flat := chart_node([7.0, 7.0, 7.0], 6, 3)
	mut dot_rows := 0
	for row in flat.children {
		if row.spans[0].text.contains('⡀') || row.spans[0].text.runes().any(it != ` `) {
			dot_rows++
		}
	}
	// flat line occupies exactly one braille dot row band (<=2 cell rows)
	assert dot_rows <= 2
	empty := chart_node([], 5, 2)
	assert empty.children.len == 2
	assert empty.children[0].spans[0].text == '     '
}

fn test_chart_state_reveal_advance() {
	mut s := new_chart_state()
	assert s.reveal == 0.0
	n0 := chart_state_node(&s, [0.0, 10.0], 10, 3)
	assert n0.children[0].spans[0].text == ' '.repeat(10)
	s.advance()
	assert s.reveal > 0.0
	s.set_reveal(2.0)
	assert s.reveal == 1.0
	n1 := chart_state_node(&s, [0.0, 10.0], 10, 3)
	mut any_dot := false
	for row in n1.children {
		if row.spans[0].text.runes().any(it != ` `) {
			any_dot = true
		}
	}
	assert any_dot
}

fn test_gauge_clamps_and_labels() {
	n := gauge_node('RAM', 0.42, 20)
	assert n.id == 'gauge'
	assert n.spans[2].text == ' 42%'
	full := gauge_node_t('', 1.5, 12, light_theme())
	assert full.spans[1].text == ' 100%'
	zero_g := gauge_node('', -1.0, 12)
	assert zero_g.spans[1].text == ' 0%'
}

fn test_checkbox_toggle_and_keys() {
	mut s := new_checkbox_state(false)
	assert !s.checked
	assert checkbox_node(&s, 'agree').text == '[ ] agree'
	s.toggle()
	assert s.checked
	assert checkbox_node(&s, 'agree').text == '[x] agree'
	assert s.handle_key(.space)
	assert !s.checked
	assert !s.handle_key(.left)
	assert checkbox_node_t(&s, 'x', light_theme()).focusable
}

fn row_width(n Node) int {
	mut w := 0
	for s in n.spans {
		w += str_width(s.text)
	}
	return w
}

fn test_toast_lifecycle_and_fade() {
	mut s := new_toast('saved')
	assert s.visible()
	n := toast_node(&s, 20)
	assert n.id == 'toast'
	assert n.spans[0].text.contains('saved')
	assert row_width(n) == 20
	for _ in 0 .. s.ttl {
		s.advance()
	}
	assert !s.visible()
	assert toast_node(&s, 20).text == ''
	s.show('again')
	assert s.visible()
	assert toast_node_t(&s, 10, light_theme()).spans[0].text.contains('again')
}

fn test_dialog_box_shape() {
	n := dialog_node('Hi', 'line one\nline two', 16)
	assert n.id == 'dialog'
	assert n.focusable
	// top border + 2 body lines + bottom border
	assert n.children.len == 4
	for row in n.children {
		assert row_width(row) == 16
	}
	assert n.children[0].spans[1].text == 'Hi'
	assert n.children[1].spans[1].text.trim_space() == 'line one'
	assert dialog_node_t('T', 'b', 10, light_theme()).children.len == 3
}

fn test_modal_open_reveal_close() {
	mut s := new_modal()
	assert !s.is_open()
	assert modal_node(&s, 'T', 'body', 20).children.len == 0
	s.show()
	assert s.is_open()
	// reveal: first advance already shows the top border row
	s.advance()
	partial := modal_node(&s, 'T', 'body', 20)
	assert partial.children.len >= 1
	assert partial.id == 'modal'
	for _ in 0 .. 20 {
		s.advance()
	}
	full := modal_node(&s, 'T', 'body', 20)
	// top + body + hint + bottom
	assert full.children.len == 4
	s.hide()
	assert !s.is_open()
	assert modal_node_t(&s, 'T', 'body', 20, light_theme()).children.len == 0
}

fn test_canvas_pixels_line_rect_clear() {
	mut c := new_canvas(4, 2)
	c.set_pixel(0, 0)
	n := canvas_node(&c)
	assert n.id == 'canvas'
	assert n.children.len == 2
	// dot (0,0) is bit 0x01 of the first cell
	assert n.children[0].spans[0].text.runes()[0] == rune(0x2801)
	// out-of-bounds is ignored, no panic
	c.set_pixel(-5, 99)
	c.clear()
	assert canvas_node(&c).children[0].spans[0].text == '    '
	// horizontal line along the bottom dot row of the last cell row
	c.line(0, 7, 7, 7)
	bottom := canvas_node(&c).children[1].spans[0].text
	assert bottom.runes().any(it != ` `)
	// rect outline sets all four corners (dot coords of a 4x2 canvas:
	// full border)
	c.clear()
	c.rect(0, 0, 8, 8)
	r := canvas_node_t(&c, light_theme())
	// corner cell: top edge (dy0: dx0+dx1) + left edge (dx0: all dy)
	assert r.children[0].spans[0].text.runes()[0] == rune(0x2800 + 0x01 + 0x02 + 0x04 + 0x08 + 0x40)
	assert new_canvas(0, 0).bits.len == 0
	assert new_canvas(-2, 3).width == 0
}

fn test_select_open_choose_cycle() {
	mut s := new_select(['Dark', 'Light', 'Solarized'], 5)
	assert s.selected == 2
	assert !s.expanded
	closed := select_node(&s)
	assert closed.children.len == 1
	assert closed.children[0].text.contains('Solarized')
	assert closed.focusable
	// closed: Down wraps 2 -> 0
	assert s.handle_key(.down)
	assert s.selected == 0
	// open, move highlight, confirm with Enter
	assert s.handle_key(.enter)
	assert s.expanded
	assert s.handle_key(.down)
	assert s.selected == 0
	open_node := select_node(&s)
	assert open_node.children.len == 4
	assert s.handle_key(.enter)
	assert !s.expanded
	assert s.selected == 1
	// open then Esc cancels without choosing
	s.open()
	s.handle_key(.down)
	assert s.highlight == 2
	assert s.handle_key(.escape)
	assert !s.expanded
	assert s.selected == 1
	assert select_node_t(&s, light_theme()).id == 'select'
	mut empty := new_select([], 0)
	assert !empty.handle_key(.down)
}

fn test_command_palette_filter_choose() {
	mut s := new_command_palette(['Open file', 'Save', 'Save all', 'Quit'])
	assert !s.is_open()
	assert !s.handle_key(.down, '', false, false)
	s.open()
	assert s.is_open()
	assert s.filtered().len == 4
	// type query 'sa' -> Save / Save all remain
	assert s.handle_key(.null, 's', false, false) || s.input.text.len > 0
	s.handle_key(.null, 'a', false, false)
	f := s.filtered()
	assert f.len == 2 && f[0] == 'Save'
	// Down (arrow only) moves highlight; Enter closes keeping choice
	assert s.handle_key(.down, '', false, false)
	assert (s.selected() or { '' }) == 'Save all'
	s.handle_key(.enter, '', false, false)
	assert !s.is_open()
	assert (s.selected() or { '' }) == 'Save all'
	// Esc closes without emphasis on choice; node empty when closed
	s.open()
	s.handle_key(.escape, '', false, false)
	assert !s.is_open()
	assert command_palette_node(&s).children.len == 0
	assert command_palette_node_t(&s, light_theme()).id == 'palette'
}

fn test_bar_chart_levels() {
	n := bar_chart_node([0.0, 10.0], 2, 3)
	assert n.id == 'barchart'
	assert n.children.len == 3
	// max bar reaches the top row, min bar only the bottom row
	assert n.children[0].spans[0].text.runes()[1] == `█`
	assert n.children[0].spans[0].text.runes()[0] == ` `
	assert n.children[2].spans[0].text.runes()[0] == `█`
	assert bar_chart_node([], 4, 2).children[0].spans[0].text == '    '
	assert bar_chart_node_t([1.0], 3, 2, light_theme()).children.len == 2
}

fn test_table_state_selection_window() {
	mut s := new_table(['Name', 'Val'], [['a', '1'], ['b', '2'], ['c', '3'], ['d', '4']])
	assert s.handle_key(.down)
	assert s.selected == 1
	assert s.handle_key(.end)
	assert s.selected == 3
	assert !s.handle_key(.down)
	assert s.handle_key(.home)
	assert s.selected == 0
	start, end := s.visible_range(2)
	assert start == 0 && end == 2
	s.set_selected(3)
	start2, end2 := s.visible_range(2)
	assert start2 == 2 && end2 == 4
	n := table_state_node(&s, 2)
	assert n.id == 'table'
	// header + separator + 2 body rows
	assert n.children.len == 4
	assert n.children[0].spans[0].text.contains('Name')
	// selected row (last body row) carries the accent background
	last := n.children[3]
	mut has_bg := false
	for sp in last.spans {
		if sp.has_bg {
			has_bg = true
		}
	}
	assert has_bg
	assert table_state_node_t(&s, 2, light_theme()).focusable
}

fn test_help_node_joins_bindings() {
	n := help_node(['M dialog', 'T toast'])
	assert n.id == 'help'
	mut joined := ''
	for sp in n.spans {
		joined += sp.text
	}
	assert joined == 'M dialog  ·  T toast'
	assert help_node_t([], light_theme()).spans.len == 0
}

fn test_log_viewer_follow_and_scroll() {
	mut s := new_log_viewer()
	for i in 0 .. 10 {
		s.append('line${i}')
	}
	start, end := s.visible_range(3)
	assert start == 7 && end == 10
	// scroll up leaves follow mode
	assert s.handle_key(.up)
	assert !s.follow
	start2, _ := s.visible_range(3)
	assert start2 == 6
	// End returns to follow
	assert s.handle_key(.end)
	assert s.follow
	start3, _ := s.visible_range(3)
	assert start3 == 7
	// appends keep following the newest lines
	s.append('line10')
	start4, end4 := s.visible_range(3)
	assert start4 == 8 && end4 == 11
	n := log_viewer_node(&s, 20, 3)
	assert n.id == 'logviewer'
	assert n.children.len == 3
	assert n.children[2].text == 'line10'
	assert log_viewer_node_t(&s, 20, 3, light_theme()).focusable
}

fn join_row_text(n Node) string {
	mut s := ''
	for sp in n.spans {
		s += sp.text
	}
	return s
}

fn test_chart_multi_dots_and_braille() {
	series := [
		ChartSeries{
			label:  'close'
			values: [0.0, 5.0, 10.0]
			dots:   true
		},
		ChartSeries{
			label:  'ema'
			values: [10.0, 5.0, 0.0]
		},
	]
	n := chart_multi_node(series, 10, 4)
	assert n.id == 'chart'
	// legend row + 4 plot rows
	assert n.children.len == 5
	legend := join_row_text(n.children[0])
	assert legend.contains('close') && legend.contains('ema')
	// ascending dots: ● bottom-left and top-right
	bottom := join_row_text(n.children[4])
	top := join_row_text(n.children[1])
	assert bottom.runes()[0] == `●`
	assert top.runes().last() == `●`
	assert chart_multi_node_t(series, 10, 4, light_theme()).children.len == 5
	assert chart_multi_node([], 10, 4).children.len == 0
}

fn test_donut_fill_states() {
	th := light_theme()
	full := donut_node_t(1.0, 8, 4, th)
	assert full.id == 'donut'
	assert full.children.len == 4
	mut saw_accent := false
	for row in full.children {
		assert row_width(row) == 8
		for sp in row.spans {
			if sp.has_fg && sp.fg == th.accent {
				saw_accent = true
			}
		}
	}
	assert saw_accent
	empty := donut_node_t(0.0, 8, 4, th)
	mut empty_accent_runes := 0
	mut full_accent_runes := 0
	for row in empty.children {
		for sp in row.spans {
			if sp.has_fg && sp.fg == th.accent {
				empty_accent_runes += sp.text.runes().len
			}
		}
	}
	for row in full.children {
		for sp in row.spans {
			if sp.has_fg && sp.fg == th.accent {
				full_accent_runes += sp.text.runes().len
			}
		}
	}
	// at ratio 0 only the exact top-center dot(s) at angle 0 count
	assert empty_accent_runes < full_accent_runes
	assert donut_node(0.5, 6, 3).children.len == 3
}

fn test_contrast_fg_picks_readable() {
	white := tui.Color{ r: 255, g: 255, b: 255 }
	black := tui.Color{ r: 0, g: 0, b: 0 }
	assert contrast_fg(black) == white
	assert contrast_fg(white) == black
	// mid gray: black wins on WCAG contrast (5.3 vs 3.9)
	assert contrast_fg(tui.Color{ r: 128, g: 128, b: 128 }) == black
	// indigo (theme accent): white wins
	assert contrast_fg(tui.Color{ r: 63, g: 81, b: 181 }) == white
}

fn test_colorize_node_variants() {
	red := tui.Color{ r: 255, g: 0, b: 0 }
	blue := tui.Color{ r: 0, g: 0, b: 255 }
	orig := text_node('hi')
	n := colorize_node(orig, red, blue)
	assert n.text == 'hi' && n.fg == red && n.bg == blue && n.paint_bg
	// the source value is untouched (nodes pass by copy)
	assert orig.bg != blue
	auto_dark := colorize_auto(text_node('x'), tui.Color{ r: 0, g: 0, b: 0 })
	assert auto_dark.fg == tui.Color{ r: 255, g: 255, b: 255 }
	auto_light := colorize_auto(text_node('x'), tui.Color{ r: 255, g: 255, b: 255 })
	assert auto_light.fg == tui.Color{ r: 0, g: 0, b: 0 }
	th := light_theme()
	themed := colorize_theme(text_node('y'), th)
	assert themed.fg == th.fg && themed.bg == th.bg && themed.paint_bg
}

fn test_wrapped_spans_preserves_styles() {
	red := tui.Color{ r: 255, g: 0, b: 0 }
	blue := tui.Color{ r: 0, g: 0, b: 255 }
	n := wrapped_spans_node([
		Span{
			text:   'hello '
			fg:     red
			has_fg: true
			bold:   true
		},
		Span{
			text:   'world foo'
			fg:     blue
			has_fg: true
		},
	], 5)
	assert n.children.len == 3
	assert join_row_text(n.children[0]) == 'hello'
	assert n.children[0].spans[0].fg == red && n.children[0].spans[0].bold
	assert join_row_text(n.children[1]) == 'world'
	assert n.children[1].spans[0].fg == blue && !n.children[1].spans[0].bold
	assert join_row_text(n.children[2]) == 'foo'
	// explicit newline forces a break, style carried over
	nl := wrapped_spans_node([
		Span{
			text:   'a\nb'
			fg:     red
			has_fg: true
		},
	], 10)
	assert nl.children.len == 2
	assert join_row_text(nl.children[1]) == 'b'
}

fn test_wrapped_spans_hard_breaks_long_word() {
	n := wrapped_spans_node([
		Span{
			text:   'abcdefgh'
			fg:     tui.Color{ r: 0, g: 255, b: 0 }
			has_fg: true
		},
	], 3)
	assert n.children.len == 3
	assert join_row_text(n.children[0]) == 'abc'
	assert join_row_text(n.children[1]) == 'def'
	assert join_row_text(n.children[2]) == 'gh'
	assert n.children[2].spans[0].has_fg
}

fn test_snapshot_text_and_ansi() {
	mut b := ll.new_cell_buffer(6, 2)
	b.set_text(0, 0, 'hi', tui.Color{ r: 255, g: 0, b: 0 }, tui.Color{})
	b.set_text(0, 1, 'yo', tui.Color{}, tui.Color{})
	assert snapshot_text(&b) == 'hi\nyo'
	ansi := snapshot_ansi(&b)
	assert ansi.contains('hi')
	assert ansi.contains('38;2;255;0;0')
	assert ansi.contains('\x1b[0m')
	mut wide := ll.new_cell_buffer(4, 1)
	wide.set_text(0, 0, 'あ', tui.Color{}, tui.Color{})
	assert snapshot_text(&wide) == 'あ'
}

fn test_radio_group_selection() {
	mut s := new_radio_group(['a', 'b', 'c'], 5)
	assert s.selected == 2
	assert s.handle_key(.up)
	assert s.selected == 1
	assert !s.handle_key(.up) == false
	assert s.handle_key(.k) || s.selected == 0
	assert !s.set_selected(0)
	assert s.set_selected(1)
	n := radio_group_node(&s)
	assert n.children.len == 3
	assert n.children[1].text == '(●) b'
	assert n.children[0].text == '( ) a'
	assert radio_group_node_t(&s, light_theme()).id == 'radiogroup'
}
