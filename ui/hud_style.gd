extends RefCounted

const TITLE := preload("res://ui/fonts/title.ttf")
const TEXT := preload("res://ui/fonts/text.ttf")
const CREAM := Color("#fff4dc")
const GOLD := Color("#ffd76b")
const INK := Color("#2a1420")
const FACE := Color("#23252ff5")
const RIM := Color("#e9a93c")

static func panel(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	return box

## The dark plate with a gold rim shared by notices, menus and results.
static func card(radius: int, margin := Vector2(24, 14)) -> StyleBoxFlat:
	var box := panel(FACE, RIM, radius)
	box.corner_detail = 12
	box.shadow_color = Color("#0b0c1470")
	box.shadow_size = 10
	box.shadow_offset = Vector2(0, 5)
	box.content_margin_left = margin.x
	box.content_margin_right = margin.x
	box.content_margin_top = margin.y
	box.content_margin_bottom = margin.y
	return box

static func label(label: Label, px: int, color: Color, display := true) -> void:
	label.add_theme_font_override("font", TITLE if display else TEXT)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", ceili(px * .22) if display else 0)
	label.add_theme_color_override("font_shadow_color", Color("#0b0c1488"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", maxi(2, px / 14))
	label.add_theme_constant_override("shadow_outline_size", ceili(px * .22) if display else 0)

static func button(b: Button, caption: String, callback: Callable, primary := false) -> void:
	b.text = caption
	b.custom_minimum_size = Vector2(0, 74)
	b.pressed.connect(callback)
	dress(b, primary)

## Raised face, lit edge on focus and a pressed state that sinks.
static func dress(b: Button, primary := false) -> void:
	b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", 32)
	var ink := Color("#4a2208") if primary else CREAM
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, .45))
	b.add_theme_color_override("font_outline_color", Color("#fff0b880") if primary else INK)
	b.add_theme_constant_override("outline_size", 3 if primary else 6)
	var face := Color("#ffbf3a") if primary else Color("#343746")
	var edge := Color("#a85c12") if primary else Color("#15161e")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(20)
		box.corner_detail = 10
		box.content_margin_left = 22
		box.content_margin_right = 22
		box.content_margin_top = 8
		box.content_margin_bottom = 13
		if state == "focus":
			box.draw_center = false
			box.set_border_width_all(4)
			box.border_color = Color("#fff0b0")
			box.set_expand_margin_all(4)
			box.set_corner_radius_all(24)
		else:
			box.bg_color = face
			box.border_color = edge
			box.border_width_bottom = 7
			box.shadow_color = Color("#0b0c1455")
			box.shadow_size = 4
			box.shadow_offset = Vector2(0, 3)
			if state == "hover":
				box.bg_color = face.lightened(.12)
			elif state == "pressed":
				box.bg_color = face.darkened(.14)
				box.border_width_bottom = 2
				box.content_margin_top = 13
				box.content_margin_bottom = 8
			elif state == "disabled":
				box.bg_color = Color(face, .4)
		b.add_theme_stylebox_override(state, box)

static func icon(texture: Texture2D, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = Vector2.ONE * side
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## Fills a flow with the words of a sentence. Words in [brackets] become key caps.
static func fill_words(flow: HFlowContainer, sentence: String, px: int, color := CREAM) -> float:
	for old in flow.get_children():
		flow.remove_child(old)
		old.queue_free()
	var gap := roundi(px * .28)
	flow.add_theme_constant_override("h_separation", gap)
	flow.add_theme_constant_override("v_separation", 4)
	var width := 0.0
	var parts := sentence.replace("[", "\n[").replace("]", "]\n").split("\n", false)
	for part in parts:
		var key := part.begins_with("[")
		for word in ([part.trim_prefix("[").trim_suffix("]")] if key else part.split(" ", false)):
			var text := Label.new()
			text.text = word
			text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			label(text, px, Color("#3a2010") if key else color, false)
			if key:
				var cap := panel(Color("#ffe9b8"), Color("#b87420"), roundi(px * .32))
				cap.set_border_width_all(2)
				cap.border_width_bottom = maxi(4, px / 7)
				cap.content_margin_left = px * .38
				cap.content_margin_right = px * .38
				text.add_theme_stylebox_override("normal", cap)
				text.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
			text.mouse_filter = Control.MOUSE_FILTER_IGNORE
			flow.add_child(text)
			width += text.get_combined_minimum_size().x + gap
	return width
