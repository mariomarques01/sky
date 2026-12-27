extends Control

const FONT := preload("res://ui/fonts/title.ttf")
const STAR_FULL := preload("res://ui/hud_art/star_full.svg")
const STAR_EMPTY := preload("res://ui/hud_art/star_empty.svg")
const GOLD := Color("#ffd588")
const LANDSCAPE := preload("res://ui/title/island_landscape.webp")
const ART_SIZE := Vector2(1280, 720)
const MEDALLIONS := [Vector2(194, 558), Vector2(486, 489)]
const GOLD_LIGHT := Color("#ffe7a4")
const GOLD_DARK := Color("#98551f")
const BURGUNDY := Color("#641d38")

var frame := Rect2()
var art_scale := 1.0
var back_button: Button

var island_buttons: Array[Button] = []
var current_section := ""
var unlocked: Array[bool] = []

func _ready() -> void:
	custom_minimum_size = Vector2(750, 422)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in Scenes.ISLANDS.size():
		var island := Button.new()
		style_hotspot(island)
		island.focus_entered.connect(queue_redraw)
		island.focus_exited.connect(queue_redraw)
		island.mouse_entered.connect(queue_redraw)
		island.mouse_exited.connect(queue_redraw)
		island.pressed.connect(Scenes.travel.bind(index))
		add_child(island)
		island_buttons.append(island)
	resized.connect(layout_nodes)
	refresh()

func refresh(section := "") -> void:
	current_section = section
	unlocked.clear()
	for index in island_buttons.size():
		var entry: Array = Scenes.ISLANDS[index]
		var available := Scenes.is_island_unlocked(index)
		unlocked.append(available)
		var current: bool = entry[1] == current_section
		var completed := bool(Save.data.get_value(entry[1], "concluido", false))
		var stars := clampi(int(Save.data.get_value(entry[1], "estrelas", 0)), 0, 3)
		var status := "ILHA ATUAL" if current else ("BLOQUEADA" if not available else (
			"CONCLUÍDA" if completed else "DISPONÍVEL"))
		var island := island_buttons[index]
		island.text = "%s\n%s\n%s" % [entry[0], "★".repeat(stars) + "☆".repeat(3 - stars), status]
		island.disabled = not available or current

	layout_nodes()

func focus_first() -> void:
	for island in island_buttons:
		if not island.disabled:
			island.grab_focus()
			return

func enable_back(callback: Callable) -> void:
	back_button = Button.new()
	back_button.text = "Voltar"
	style_hotspot(back_button)
	back_button.focus_entered.connect(queue_redraw)
	back_button.focus_exited.connect(queue_redraw)
	back_button.pressed.connect(callback)
	add_child(back_button)

func style_hotspot(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, empty)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color",
		"font_focus_color", "font_hover_pressed_color", "font_outline_color"]:
		button.add_theme_color_override(color, Color.TRANSPARENT)
	button.add_theme_font_size_override("font_size", 1)

func layout_nodes() -> void:
	art_scale = minf(size.x / ART_SIZE.x, size.y / ART_SIZE.y)
	frame = Rect2((size - ART_SIZE * art_scale) * .5, ART_SIZE * art_scale)
	for index in island_buttons.size():
		place_hotspot(island_buttons[index], MEDALLIONS[index], 152.0)
	if back_button:
		place_hotspot(back_button, Vector2(60, 55), 92.0)
	queue_redraw()

func place_hotspot(button: Button, center: Vector2, diameter: float) -> void:
	button.size = Vector2.ONE * diameter * art_scale
	button.position = frame.position + center * art_scale - button.size * .5

func _draw() -> void:
	if unlocked.is_empty() or art_scale <= 0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#23364a"))
	draw_texture_rect(LANDSCAPE, frame, false)
	draw_set_transform(frame.position, 0, Vector2.ONE * art_scale)
	draw_route()
	draw_plaque(Rect2(378, 33, 524, 76), "MAPA DAS ILHAS", 43, BURGUNDY, GOLD_LIGHT)
	var marked := 0
	for index in island_buttons.size():
		if island_buttons[index].has_focus() or Scenes.ISLANDS[index][1] == current_section:
			marked = index
		draw_medallion(index)
	draw_plaque(Rect2(102, 276, 264, 73), Scenes.ISLANDS[marked][0], 25, Color("#f4d6a0"), BURGUNDY)
	if back_button:
		var center := Vector2(60, 55)
		draw_coin(center, 36, BURGUNDY, GOLD_LIGHT)
		if back_button.has_focus():
			draw_arc(center, 41.0, 0, TAU, 64, Color.WHITE, 3.0, true)
		draw_centered("←", center + Vector2(0, 15), 45)
	draw_set_transform(Vector2.ZERO)

func draw_route() -> void:
	var path := PackedVector2Array([
		Vector2(106, 633), Vector2(115, 610), Vector2(146, 584), MEDALLIONS[0],
		Vector2(251, 556), Vector2(322, 553), Vector2(383, 541), Vector2(420, 522),
		Vector2(450, 501), MEDALLIONS[1],
	])
	if not unlocked[1]:
		path.resize(4)
	draw_polyline(path, Color("#ffb52388"), 19, true)
	draw_polyline(path, GOLD, 8, true)
	draw_polyline(path, GOLD_LIGHT, 3, true)

func draw_medallion(index: int) -> void:
	var center: Vector2 = MEDALLIONS[index]
	var entry: Array = Scenes.ISLANDS[index]
	var available := unlocked[index]
	var current: bool = entry[1] == current_section
	var completed := bool(Save.data.get_value(entry[1], "concluido", false))
	var focused := island_buttons[index].has_focus() or island_buttons[index].is_hovered()
	var radius := 57.0
	var fill := Color("#b36b1d") if available and not completed else BURGUNDY
	var rim := GOLD_LIGHT if available else Color("#d7cabe")
	if not available:
		fill = Color("#696158")
	if focused or current:
		draw_circle(center, radius + 13, Color("#ffc83d66"), true, -1, true)
		draw_arc(center, radius + 7, 0, TAU, 64, GOLD_LIGHT, 4.0, true)
	draw_coin(center, radius, fill, rim)
	draw_centered(str(index + 1), center + Vector2(0, 15), 61, rim)
	for side in [-1.0, 1.0]:
		draw_set_transform(frame.position + (center + Vector2(12.0 * side, 44)) * art_scale,
			side * -.65, Vector2.ONE * art_scale)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -16), Vector2(7, -5), Vector2(5, 4),
			Vector2(0, 12), Vector2(-5, 4), Vector2(-7, -5)]), rim)
	draw_set_transform(frame.position, 0, Vector2.ONE * art_scale)
	if not available:
		draw_lock(center + Vector2(44, 32))
		return
	var stars := clampi(int(Save.data.get_value(entry[1], "estrelas", 0)), 0, 3)
	for star in 3:
		var position := center + Vector2((star - 1) * 36, 72)
		var side := 40.0
		draw_texture_rect(STAR_FULL if star < stars else STAR_EMPTY,
			Rect2(position - Vector2(side * .5, side * .75), Vector2.ONE * side), false)
	if current:
		draw_plaque(Rect2(center + Vector2(-68, 84), Vector2(136, 30)),
			"ILHA ATUAL", 16, BURGUNDY, GOLD_LIGHT)

func draw_coin(center: Vector2, radius: float, fill: Color, rim: Color) -> void:
	draw_circle(center + Vector2(0, 7), radius + 5, Color("#43271ba8"), true, -1, true)
	draw_circle(center, radius + 3, GOLD_DARK if rim == GOLD_LIGHT else Color("#514439"), true, -1, true)
	draw_circle(center, radius, rim, true, -1, true)
	draw_circle(center, radius - 6, fill, true, -1, true)
	draw_arc(center, radius - 10, PI, TAU, 32, Color(rim, .48), 3, true)

func draw_lock(center: Vector2) -> void:
	draw_circle(center, 24, Color("#322923"), true, -1, true)
	draw_arc(center + Vector2(0, -4), 9, PI, TAU, 18, Color("#e3d4bd"), 4, true)
	draw_rect(Rect2(center + Vector2(-13, -5), Vector2(26, 18)), Color("#e3d4bd"))
	draw_circle(center + Vector2(0, 2), 3.0, Color("#514439"), true, -1, true)

func draw_plaque(rect: Rect2, label: String, font_size: int, fill: Color, ink: Color) -> void:
	var top := rect.position
	var bottom := rect.end
	var middle := rect.get_center().y
	var outline := PackedVector2Array([
		Vector2(top.x, middle), top + Vector2(24, 0), Vector2(bottom.x - 24, top.y),
		Vector2(bottom.x, middle), bottom - Vector2(24, 0), Vector2(top.x + 24, bottom.y),
	])
	draw_colored_polygon(outline, fill)
	outline.append(outline[0])
	draw_polyline(outline, GOLD_DARK, 9, true)
	draw_polyline(outline, GOLD_LIGHT, 4, true)
	draw_centered(label, rect.get_center() + Vector2(0, font_size * .33), font_size, ink)

func draw_centered(text: String, baseline: Vector2, font_size: int, ink := GOLD_LIGHT) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start := baseline - Vector2(width * .5, 0)
	draw_string_outline(FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#4a2438") if ink != BURGUNDY else Color("#ffe7b88c"))
	draw_string(FONT, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
