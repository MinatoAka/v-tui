module vtui

import term.ui as tui

fn test_progress_bar_fill() {
	assert progress_bar(10, 0.5).text == '[#####-----]'
	assert progress_bar(10, 0).text == '[----------]'
	assert progress_bar(10, 1).text == '[##########]'
	assert progress_bar(0, 0.5).text == '[]'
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
