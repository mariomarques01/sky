extends RefCounted

static func panel(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	return box
static func label(label: Label, px: int, color: Color) -> void:
	label.add_theme_font_override("font",preload("res://ui/fonts/hud.ttf"))
	label.add_theme_font_size_override("font_size",px)
	label.modulate = color
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_color_override("font_outline_color",Color("#362b31"))
static func button(b: Button, caption: String, callback: Callable) -> void:
	b.add_theme_font_override("font",preload("res://ui/fonts/hud.ttf"))
	b.text = caption
	b.custom_minimum_size = Vector2(0,74)
	b.add_theme_font_size_override("font_size",32)
	b.add_theme_stylebox_override("normal",panel(Color("#23252fee"),Color("#e4a545"),16))
	b.pressed.connect(callback)
