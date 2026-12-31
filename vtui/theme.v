module vtui

import term.ui as tui

// Theme groups the palette widgets use for their chrome (selection,
// dimmed text, accents, borders), so apps can restyle every widget
// from one place instead of hardcoding colors per call site.
pub struct Theme {
pub mut:
	fg        tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	bg        tui.Color
	dim_fg    tui.Color = tui.Color{ r: 170, g: 170, b: 170 }
	accent    tui.Color = tui.Color{ r: 63, g: 81, b: 181 }
	accent_fg tui.Color = tui.Color{ r: 255, g: 255, b: 255 }
	border    tui.Color = tui.Color{ r: 120, g: 120, b: 120 }
}

// default_theme returns the standard dark theme explicit (same values
// as the struct defaults).
pub fn default_theme() Theme {
	return Theme{}
}

// light_theme returns a light-background variant of the palette.
pub fn light_theme() Theme {
	return Theme{
		fg:        tui.Color{ r: 24, g: 24, b: 24 }
		bg:        tui.Color{ r: 245, g: 245, b: 245 }
		dim_fg:    tui.Color{ r: 120, g: 120, b: 120 }
		accent:    tui.Color{ r: 63, g: 81, b: 181 }
		accent_fg: tui.Color{ r: 255, g: 255, b: 255 }
		border:    tui.Color{ r: 150, g: 150, b: 150 }
	}
}
