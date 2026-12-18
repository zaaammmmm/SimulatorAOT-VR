class_name UiTheme
extends RefCounted

const BG_DARK := Color(0.05, 0.08, 0.065, 0.84)
const BG_PANEL := Color(0.08, 0.12, 0.1, 0.9)
const ACCENT := Color(0.24, 0.62, 0.39, 1.0)
const ACCENT_BRIGHT := Color(0.32, 0.78, 0.5, 1.0)
const GOLD := Color(0.95, 0.76, 0.28, 1.0)
const CYAN := Color(0.22, 0.78, 0.96, 1.0)
const CORAL := Color(0.96, 0.36, 0.28, 1.0)
const TEXT := Color(0.94, 0.96, 0.94, 1.0)
const MUTED := Color(0.7, 0.76, 0.72, 1.0)


static func panel_box(bg: Color = BG_DARK, border: Color = Color(0.28, 0.52, 0.36, 0.55), radius: int = 14, pad: int = 20) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func style_button(btn: Button, primary: bool = false) -> void:
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.custom_minimum_size = Vector2(260, 52)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var normal := panel_box(
		Color(0.16, 0.42, 0.27, 0.95) if primary else BG_PANEL,
		ACCENT_BRIGHT if primary else Color(0.34, 0.5, 0.4, 0.65),
		10,
		10
	)
	var hover := panel_box(
		ACCENT_BRIGHT if primary else Color(0.14, 0.22, 0.17, 0.95),
		GOLD if primary else ACCENT_BRIGHT,
		10,
		10
	)
	var pressed := panel_box(
		Color(0.12, 0.32, 0.2, 0.98),
		GOLD,
		10,
		10
	)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("pressed", pressed)


static func make_bar(fill_color: Color, min_size: Vector2 = Vector2(180, 14)) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.custom_minimum_size = min_size

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.06, 0.05, 0.85)
	bg.border_color = Color(0.35, 0.45, 0.38, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(5)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


static func make_label(text: String, size: int = 18, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
