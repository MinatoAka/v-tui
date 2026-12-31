module vtui

import term.ui as tui
import vtui.lowlevel as ll

fn test_code_block_comment_and_string_styles() {
	n := code_block_node('// hi\nlet x = "str"', false)
	assert n.id == 'code'
	assert n.children.len == 2
	comment := n.children[0].spans[0]
	assert comment.text == '// hi' && comment.dim && comment.italic
	line2 := n.children[1].spans
	mut found_string := false
	for s in line2 {
		if s.text == '"str"' {
			found_string = true
			assert s.fg == tui.Color{ r: 120, g: 220, b: 120 }
		}
		if s.text == 'let' {
			// plain identifier inherits node fg (no explicit fg)
			assert !s.has_fg
		}
	}
	assert found_string
}

fn test_code_block_keyword_and_number_colors() {
	n := code_block_node('fn main() { return 42 }', false)
	spans := n.children[0].spans
	mut kw := false
	mut num := false
	for s in spans {
		if s.text == 'fn' {
			kw = true
			assert s.bold && s.fg == tui.Color{ r: 100, g: 180, b: 255 }
		}
		if s.text == '42' {
			num = true
			assert s.fg == tui.Color{ r: 255, g: 170, b: 80 }
		}
	}
	assert kw && num
}

fn test_code_block_line_numbers() {
	n := code_block_node('a\nb\nc', true)
	assert n.children.len == 3
	assert n.children[0].spans[0].text == '1 '
	assert n.children[0].spans[0].dim
	assert n.children[2].spans[0].text == '3 '
	// code text follows the number prefix
	assert n.children[0].spans[1].text == 'a'
}

fn test_code_block_paints_styles_into_buffer() {
	mut root := code_block_node('fn x() {}', false)
	layout_root(mut root, 20, 2)
	mut b := ll.new_cell_buffer(20, 2)
	paint_node(mut b, root, tui.Color{})
	assert b.get_cell(0, 0).ch == 'f'
	assert b.get_cell(0, 0).fg == tui.Color{ r: 100, g: 180, b: 255 }
	assert b.get_cell(0, 0).bold
}

fn test_markdown_heading_and_bullet() {
	n := markdown_node('# Title\n\n- item one', 0)
	assert n.id == 'markdown'
	// heading row, blank row, bullet row
	assert n.children.len == 3
	h := n.children[0].spans[0]
	assert h.text == 'Title' && h.bold && h.fg == tui.Color{ r: 100, g: 180, b: 255 }
	assert n.children[2].spans[0].text == '• '
}

fn test_markdown_inline_styles() {
	n := markdown_node('a **bold** and `code` end', 0)
	spans := n.children[0].spans
	mut texts := []string{}
	for s in spans {
		texts << s.text
	}
	assert texts == ['a ', 'bold', ' and ', 'code', ' end']
	assert spans[1].bold
	assert spans[3].fg == tui.Color{ r: 120, g: 220, b: 120 }
}

fn test_markdown_fenced_code_tokenized() {
	n := markdown_node('before\n```\nfn x() {}\n```\nafter', 0)
	// before / code line / after (fence markers omitted)
	assert n.children.len == 3
	assert n.children[0].spans[0].text == 'before'
	code_spans := n.children[1].spans
	mut kw := false
	for s in code_spans {
		if s.text == 'fn' {
			kw = true
		}
	}
	assert kw
	assert n.children[2].spans[0].text == 'after'
}

fn test_markdown_wraps_by_columns() {
	n := markdown_node('hello world foo bar', 5)
	assert n.children.len == 4
	assert n.children[0].spans[0].text == 'hello'
}

fn test_markdown_link_span() {
	n := markdown_node('see [docs](https://example.com) now', 0)
	spans := n.children[0].spans
	mut found := false
	for s in spans {
		if s.text == 'docs' {
			found = true
			assert s.link == 'https://example.com'
			assert s.underline
		}
	}
	assert found
	assert spans[0].text == 'see '
}

fn test_markdown_empty_line_preserved() {
	n := markdown_node('a\n\nb', 0)
	assert n.children.len == 3
	assert n.children[1].spans.len == 1
	assert n.children[1].spans[0].text == ''
}
