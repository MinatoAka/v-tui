module vtui

import vtui.lowlevel as ll

// Cell is the low-level cell type, defined in the lowlevel submodule
// since 1.0. This alias keeps vtui.Cell working for code that walks
// a painted buffer (e.g. SelectionState).
pub type Cell = ll.Cell

// CellBuffer is the low-level frame buffer type, defined in the
// lowlevel submodule since 1.0. This alias keeps vtui.CellBuffer
// working wherever Stable signatures reference a buffer (e.g.
// SelectionState.text). Creating and painting buffers directly is
// low-level API: use v_tui.vtui.lowlevel.
pub type CellBuffer = ll.CellBuffer

// rune_width returns the column width of a rune: 2 for CJK/emoji
// (fullwidth), 0 for control and combining marks, 1 otherwise.
pub fn rune_width(r rune) int {
	return ll.rune_width(r)
}

// split_graphemes splits s into grapheme clusters: a base rune plus
// any following combining marks, variation selectors, skin-tone
// modifiers, or keycap marks; regional-indicator pairs (flags); and
// ZWJ chains the sequences terminals render as one glyph.
pub fn split_graphemes(s string) []string {
	return ll.split_graphemes(s)
}

// grapheme_width returns the column width of one grapheme cluster:
// 2 for wide clusters (CJK, most emoji, regional-indicator pairs);
// 1 for a lone combining cluster; 0 for ''.
pub fn grapheme_width(g string) int {
	return ll.grapheme_width(g)
}
