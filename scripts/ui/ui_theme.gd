extends RefCounted

## Shared warm cozy mobile-tycoon UI StyleBox builders inspired by PRD reference.
## Keeps dark-contrast top pills paired with warm cream cards & crisp borders.


static func card_cream(border_color: Color = Color("#c8a97e"), border_width: int = 2, radius: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#f7efdc")
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12.0
	sb.content_margin_top = 10.0
	sb.content_margin_right = 12.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0.15, 0.1, 0.05, 0.25)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func panel_warm_drawer() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color("#e8d9be")
	sb.border_color = Color("#8f6b43")
	sb.border_width_left = 2
	sb.border_width_top = 3
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 14.0
	sb.content_margin_top = 10.0
	sb.content_margin_right = 14.0
	sb.content_margin_bottom = 10.0
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func pill_dark(border_color: Color = Color(1, 1, 1, 0.18)) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.18, 0.92)
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12.0
	sb.content_margin_top = 5.0
	sb.content_margin_right = 12.0
	sb.content_margin_bottom = 5.0
	return sb


static func btn_solid(bg: Color, radius: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bg.darkened(0.25)
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_right = 12.0
	sb.content_margin_bottom = 6.0
	return sb


static func style_button(btn: Button, bg: Color, text_color: Color = Color.WHITE) -> void:
	btn.add_theme_stylebox_override("normal", btn_solid(bg))
	btn.add_theme_stylebox_override("hover", btn_solid(bg.lightened(0.08)))
	btn.add_theme_stylebox_override("pressed", btn_solid(bg.darkened(0.12)))
	btn.add_theme_stylebox_override("disabled", btn_solid(Color("#9ca3af")))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", Color("#f1f5f9"))


static func style_progress(bar: ProgressBar, fill_color: Color) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color("#d2c2a7")
	bg.set_corner_radius_all(4)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
