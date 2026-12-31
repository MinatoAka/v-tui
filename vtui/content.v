module vtui

import term.ui as tui

// push_span appends text to spans, merging into the last span when the
// style matches exactly (fg/has_fg/attrs/link).
fn push_span(mut spans []Span, text string, fg tui.Color, has_fg bool, bold bool, dim bool, italic bool, underline bool, inverse bool, strike bool, link string) {
	if text.len == 0 {
		return
	}
	if spans.len > 0 {
		last := spans.last()
		if last.fg == fg && last.has_fg == has_fg && last.bold == bold && last.dim == dim
			&& last.italic == italic && last.underline == underline && last.inverse == inverse
			&& last.strike == strike && last.link == link {
			spans.last().text += text
			return
		}
	}
	spans << Span{
		text:      text
		fg:        fg
		bg:        tui.Color{}
		has_fg:    has_fg
		has_bg:    false
		bold:      bold
		dim:       dim
		italic:    italic
		underline: underline
		inverse:   inverse
		strike:    strike
		link:      link
	}
}

fn push_plain(mut spans []Span, text string) {
	push_span(mut spans, text, tui.Color{}, false, false, false, false, false, false, false, '')
}

fn is_code_keyword(s string) bool {
	match s {
		'fn', 'mut', 'pub', 'struct', 'enum', 'return', 'if', 'else', 'for', 'in',
		'match', 'const', 'import', 'module', 'type', 'interface', 'go', 'defer',
		'break', 'continue', 'true', 'false', 'none', 'new', 'unsafe', 'sizeof',
		'typeof', 'dump', 'print', 'println', 'or', 'as', 'is' {
			return true
		}
		else {
			return false
		}
	}
}

fn is_ident_start(r rune) bool {
	return r == `_` || (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`)
}

fn is_ident_char(r rune) bool {
	return is_ident_start(r) || (r >= `0` && r <= `9`)
}

// tokenize_code_line splits one source line into styled spans:
// comments (dim italic gray), strings (green), keywords (blue bold),
// numbers (orange), capitalized types (yellow), everything else plain.
fn tokenize_code_line(line string) []Span {
	runes := line.runes()
	mut spans := []Span{}
	mut i := 0
	for i < runes.len {
		r := runes[i]
		if r == `/` && i + 1 < runes.len && runes[i + 1] == `/` {
			push_span(mut spans, runes[i..].string(), tui.Color{ r: 140, g: 140, b: 140 },
				true, false, true, true, false, false, false, '')
			break
		}
		if r == `'` || r == `"` {
			quote := r
			mut j := i + 1
			for j < runes.len {
				if runes[j] == `\\` {
					j += 2
					continue
				}
				if runes[j] == quote {
					j++
					break
				}
				j++
			}
			if j > runes.len {
				j = runes.len
			}
			push_span(mut spans, runes[i..j].string(), tui.Color{ r: 120, g: 220, b: 120 },
				true, false, false, false, false, false, false, '')
			i = j
			continue
		}
		if is_ident_start(r) {
			mut j := i
			for j < runes.len && is_ident_char(runes[j]) {
				j++
			}
			ident := runes[i..j].string()
			if is_code_keyword(ident) {
				push_span(mut spans, ident, tui.Color{ r: 100, g: 180, b: 255 },
					true, true, false, false, false, false, false, '')
			} else if ident.len > 0 && ident[0] >= `A` && ident[0] <= `Z` {
				push_span(mut spans, ident, tui.Color{ r: 255, g: 200, b: 100 },
					true, false, false, false, false, false, false, '')
			} else {
				push_plain(mut spans, ident)
			}
			i = j
			continue
		}
		if r >= `0` && r <= `9` {
			mut j := i
			for j < runes.len && (is_ident_char(runes[j]) || runes[j] == `.`) {
				j++
			}
			push_span(mut spans, runes[i..j].string(), tui.Color{ r: 255, g: 170, b: 80 },
				true, false, false, false, false, false, false, '')
			i = j
			continue
		}
		push_plain(mut spans, runes[i..i + 1].string())
		i++
	}
	return spans
}

// code_block_node renders source code with simple syntax highlighting
// (comments, strings, keywords, numbers, types). With line_numbers it
// prefixes each line with its dim right-aligned number.
pub fn code_block_node(code string, line_numbers bool) Node {
	lines := code.split('\n')
	num_w := lines.len.str().len
	mut rows := []Node{}
	for idx, line in lines {
		mut spans := []Span{}
		if line_numbers {
			num := '${idx + 1}'
			padded := ' '.repeat(num_w - num.len) + num + ' '
			spans << Span{
				text:   padded
				fg:     tui.Color{ r: 120, g: 120, b: 120 }
				has_fg: true
				dim:    true
			}
		}
		for s in tokenize_code_line(line) {
			spans << s
		}
		if spans.len == 0 {
			spans << Span{ text: '' }
		}
		rows << span_node(spans)
	}
	mut n := container_node(Layout{ direction: .column }, rows)
	n.id = 'code'
	return n
}

fn md_inline_spans(line string) []Span {
	runes := line.runes()
	mut spans := []Span{}
	mut buf := []rune{}
	mut bold := false
	mut italic := false
	mut code := false
	mut i := 0
	for i < runes.len {
		r := runes[i]
		if int(r) == 96 {
			if buf.len > 0 {
				if code {
					push_span(mut spans, buf.string(), tui.Color{ r: 120, g: 220, b: 120 },
						true, false, false, false, false, false, false, '')
				} else {
					push_span(mut spans, buf.string(), tui.Color{}, false,
						bold, false, italic, false, false, false, '')
				}
				buf = []rune{}
			}
			code = !code
			i++
			continue
		}
		if !code && r == `[` {
			// [text](url) hyperlink; malformed forms stay literal.
			mut j := i + 1
			for j < runes.len && runes[j] != `]` {
				j++
			}
			is_link := j + 1 < runes.len && runes[j] == `]` && runes[j + 1] == `(`
			mut k := j + 2
			if is_link {
				for k < runes.len && runes[k] != `)` {
					k++
				}
			}
			if is_link && k < runes.len {
				if buf.len > 0 {
					push_span(mut spans, buf.string(), tui.Color{}, false,
						bold, false, italic, false, false, false, '')
					buf = []rune{}
				}
				spans << Span{
					text:      runes[i + 1..j].string()
					link:      runes[j + 2..k].string()
					underline: true
				}
				i = k + 1
				continue
			}
			buf << r
			i++
			continue
		}
		if !code && r == `*` {
			if buf.len > 0 {
				push_span(mut spans, buf.string(), tui.Color{}, false,
					bold, false, italic, false, false, false, '')
				buf = []rune{}
			}
			if i + 1 < runes.len && runes[i + 1] == `*` {
				bold = !bold
				i += 2
			} else {
				italic = !italic
				i++
			}
			continue
		}
		buf << r
		i++
	}
	if buf.len > 0 {
		if code {
			push_span(mut spans, buf.string(), tui.Color{ r: 120, g: 220, b: 120 },
				true, false, false, false, false, false, false, '')
		} else {
			push_span(mut spans, buf.string(), tui.Color{}, false,
				bold, false, italic, false, false, false, '')
		}
	}
	return spans
}

fn wrap_span_lines(spans []Span, width int) []Node {
	if width <= 0 {
		return [span_node(spans)]
	}
	// Flatten to styled graphemes, then break lines by columns.
	mut cells := []string{}
	mut styles := []Span{}
	for s in spans {
		for g in split_graphemes(s.text) {
			cells << g
			styles << s
		}
	}
	if cells.len == 0 {
		return [span_node([Span{ text: '' }])]
	}
	mut rows := []Node{}
	mut start := 0
	for start < cells.len {
		mut w := 0
		mut end := start
		for end < cells.len {
			gw := grapheme_width(cells[end])
			if w + gw > width && end > start {
				break
			}
			w += gw
			end++
			if w >= width {
				break
			}
		}
		mut line_spans := []Span{}
		for k in start .. end {
			st := styles[k]
			push_span(mut line_spans, cells[k], st.fg, st.has_fg, st.bold, st.dim,
				st.italic, st.underline, st.inverse, st.strike, st.link)
			// Carry bg through push_span's fixed empty bg via direct set.
			// Guarded: push_span early-returns on empty text, so only
			// touch the last span when this grapheme actually pushed
			// (graphemes from split_graphemes are non-empty today, but
			// do not depend on that invariant here).
			if cells[k].len > 0 {
				line_spans.last().bg = st.bg
				line_spans.last().has_bg = st.has_bg
			}
		}
		rows << span_node(line_spans)
		start = end
	}
	return rows
}

// markdown_node renders a Markdown subset: ATX headings (`#` .. `######`,
// bold blue), fenced code blocks (``` lines omitted, contents tokenized
// like code_block_node), `- `/`* ` bullets, and inline **bold**, *italic*,
// and `code` spans. Other lines are paragraphs. With width > 0 lines
// hard-wrap by grapheme columns (no word-boundary search).
pub fn markdown_node(md string, width int) Node {
	mut rows := []Node{}
	mut in_fence := false
	for raw in md.split('\n') {
		if raw.starts_with('```') {
			in_fence = !in_fence
			continue
		}
		if in_fence {
			spans := tokenize_code_line(raw)
			rows << span_node(if spans.len > 0 { spans } else { [Span{ text: '' }] })
			continue
		}
		level := raw.len - raw.trim_left('#').len
		if level > 0 && level <= 6 && raw.len > level && raw[level] == ` ` {
			mut spans := md_inline_spans(raw[level + 1..])
			for mut sp in spans {
				sp.bold = true
				sp.fg = tui.Color{ r: 100, g: 180, b: 255 }
				sp.has_fg = true
			}
			for n in wrap_span_lines(spans, width) {
				rows << n
			}
			continue
		}
		if raw.starts_with('- ') || raw.starts_with('* ') {
			mut spans := [Span{
				text:   '• '
				fg:     tui.Color{ r: 140, g: 140, b: 140 }
				has_fg: true
			}]
			for s in md_inline_spans(raw[2..]) {
				spans << s
			}
			for n in wrap_span_lines(spans, width) {
				rows << n
			}
			continue
		}
		if raw.len == 0 {
			rows << span_node([Span{ text: '' }])
			continue
		}
		for n in wrap_span_lines(md_inline_spans(raw), width) {
			rows << n
		}
	}
	mut node := container_node(Layout{ direction: .column }, rows)
	node.id = 'markdown'
	return node
}
