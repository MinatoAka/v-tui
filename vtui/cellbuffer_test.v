module vtui

import term.ui as tui

const white = tui.Color{ r: 255, g: 255, b: 255 }
const black = tui.Color{}
const indigo = tui.Color{ r: 63, g: 81, b: 181 }

fn test_new_buffer_is_blank() {
	b := new_cell_buffer(4, 3)
	assert b.width == 4
	assert b.height == 3
	assert b.cells.len == 12
	assert b.get_cell(0, 0) == blank_cell()
	assert b.get_cell(3, 2).ch == ' '
}

fn test_new_buffer_negative_dims_clamped() {
	b := new_cell_buffer(-2, 3)
	assert b.width == 0
	assert b.cells.len == 0
}

fn test_set_and_get_cell() {
	mut b := new_cell_buffer(4, 3)
	b.set_cell(1, 2, Cell{
		ch:   'A'
		fg:   white
		bg:   indigo
		bold: true
	})
	c := b.get_cell(1, 2)
	assert c.ch == 'A'
	assert c.bg == indigo
	assert c.bold
}

fn test_set_cell_out_of_bounds_is_noop() {
	mut b := new_cell_buffer(2, 2)
	b.set_cell(-1, 0, Cell{ ch: 'X' })
	b.set_cell(2, 0, Cell{ ch: 'X' })
	b.set_cell(0, 2, Cell{ ch: 'X' })
	assert b.cells.len == 4
	for cell in b.cells {
		assert cell == blank_cell()
	}
	assert b.get_cell(99, 99) == blank_cell()
}

fn test_set_text_clips_at_right_edge() {
	mut b := new_cell_buffer(5, 2)
	b.set_text(3, 0, 'abcd', white, black)
	assert b.get_cell(3, 0).ch == 'a'
	assert b.get_cell(4, 0).ch == 'b'
	assert b.cells.len == 10
}

fn test_fill_rect_stays_in_bounds() {
	mut b := new_cell_buffer(4, 4)
	b.fill_rect(2, 2, 10, 10, Cell{ ch: '#', bg: indigo })
	assert b.get_cell(2, 2).ch == '#'
	assert b.get_cell(3, 3).ch == '#'
	assert b.get_cell(1, 2) == blank_cell()
}

fn test_diff_identical_buffers_is_empty() {
	b := new_cell_buffer(3, 2)
	assert diff_cells(b, b).len == 0
	assert diff_cells(new_cell_buffer(3, 2), new_cell_buffer(3, 2)).len == 0
}

fn test_diff_reports_only_changed_cells() {
	prev := new_cell_buffer(4, 3)
	mut next := prev.clone()
	next.set_cell(1, 0, Cell{ ch: 'A' })
	next.set_text(0, 2, 'hi', white, indigo)
	changes := diff_cells(prev, next)
	assert changes.len == 3
	assert changes[0].x == 1 && changes[0].y == 0 && changes[0].cell.ch == 'A'
	assert changes[1].x == 0 && changes[1].y == 2 && changes[1].cell.ch == 'h'
	assert changes[2].x == 1 && changes[2].y == 2 && changes[2].cell.ch == 'i'
}

fn test_diff_size_mismatch_repaints_all() {
	prev := new_cell_buffer(2, 2)
	next := new_cell_buffer(3, 1)
	changes := diff_cells(prev, next)
	assert changes.len == 3
	assert changes[2].x == 2 && changes[2].y == 0
}

fn test_clear_fills_all_cells() {
	mut b := new_cell_buffer(2, 2)
	b.clear(Cell{ ch: '.', bg: indigo })
	for cell in b.cells {
		assert cell.ch == '.'
		assert cell.bg == indigo
	}
}

fn test_rune_width_classes() {
	assert rune_width(`a`) == 1
	assert rune_width(`é`) == 1
	assert rune_width(`あ`) == 2
	assert rune_width(`한`) == 2
	assert rune_width(`好`) == 2
	assert rune_width(`\n`) == 0
	assert rune_width(`\u0301`) == 0
	assert rune_width(`\u200d`) == 0
	assert rune_width(`\ufe0f`) == 0
	assert rune_width(`🏽`) == 0
}

fn test_set_text_zwj_sequence_keeps_first_glyph_only() {
	mut b := new_cell_buffer(6, 1)
	b.set_text(0, 0, 'a👨‍👩‍👧b', white, black)
	assert b.get_cell(0, 0).ch == 'a'
	assert b.get_cell(1, 0).ch == '👨‍👩‍👧'
	assert b.get_cell(2, 0).cont
	assert b.get_cell(3, 0).ch == 'b'
}

fn test_set_text_vs16_upgrades_previous_glyph_to_wide() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, '❤️x', white, black)
	assert b.get_cell(0, 0).ch == '❤️'
	assert b.get_cell(1, 0).cont
	assert b.get_cell(2, 0).ch == 'x'
}

fn test_set_text_skin_tone_modifier_dropped() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, '👍🏽x', white, black)
	assert b.get_cell(0, 0).ch == '👍🏽'
	assert b.get_cell(1, 0).cont
	assert b.get_cell(2, 0).ch == 'x'
}

fn test_set_text_wide_rune_takes_two_cells() {
	mut b := new_cell_buffer(6, 1)
	b.set_text(0, 0, 'aあb', white, black)
	assert b.get_cell(0, 0).ch == 'a'
	assert b.get_cell(1, 0).ch == 'あ'
	assert !b.get_cell(1, 0).cont
	assert b.get_cell(2, 0).cont
	assert b.get_cell(3, 0).ch == 'b'
}

fn test_set_text_wide_at_right_edge_clipped_whole() {
	mut b := new_cell_buffer(3, 1)
	b.set_text(2, 0, 'あa', white, black)
	// a wide rune that does not fit in the last column is dropped whole;
	// the following 'a' is clipped too.
	assert b.get_cell(2, 0) == blank_cell()
}

fn test_overwrite_wide_origin_clears_continuation() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, 'あ', white, black)
	b.set_text(0, 0, 'x', white, indigo)
	assert b.get_cell(0, 0).ch == 'x'
	assert !b.get_cell(1, 0).cont
	assert b.get_cell(1, 0).ch == ' '
	assert b.get_cell(1, 0).bg == indigo
}

fn test_overwrite_continuation_clears_origin() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, 'あ', white, black)
	b.set_text(1, 0, 'y', white, indigo)
	assert b.get_cell(1, 0).ch == 'y'
	assert b.get_cell(0, 0).ch == ' '
	assert !b.get_cell(0, 0).cont
}

fn test_text_node_wide_intrinsic_width() {
	assert text_node('あa').intrinsic_width == 3
	assert text_node('héllo').intrinsic_width == 5
}

fn test_split_graphemes_clusters() {
	assert split_graphemes('ab') == ['a', 'b']
	assert split_graphemes('éx') == ['é', 'x']
	assert split_graphemes('👨‍👩‍👧!') == ['👨‍👩‍👧', '!']
	assert split_graphemes('🇮🇩x') == ['🇮🇩', 'x']
}

fn test_combining_mark_preserved_in_cell() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, 'é!', white, black)
	// e + combining acute is one cluster in one cell (not dropped).
	assert b.get_cell(0, 0).ch == 'é'
	assert !b.get_cell(0, 0).cont
	assert b.get_cell(1, 0).ch == '!'
}

fn test_flag_is_one_wide_cell() {
	mut b := new_cell_buffer(4, 1)
	b.set_text(0, 0, '🇮🇩x', white, black)
	// regional-indicator pair = one wide grapheme.
	assert b.get_cell(0, 0).ch == '🇮🇩'
	assert b.get_cell(1, 0).cont
	assert b.get_cell(2, 0).ch == 'x'
	assert grapheme_width('🇮🇩') == 2
	assert grapheme_width('é') == 1
	assert grapheme_width('') == 0
}

fn test_text_node_width_counts_graphemes() {
	// e + combining acute counts once; flag counts 2.
	assert text_node('é🇮🇩').intrinsic_width == 3
}
