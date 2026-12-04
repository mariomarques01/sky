extends Control

const FONT := preload("res://ui/fonts/hud.ttf")
const GOLD := Color("#ffd588")
const ROCK := Color("#5b4364")

var island_buttons: Array[Button] = []
var current_section := ""
var unlocked: Array[bool] = []

func _ready() -> void:
	custom_minimum_size = Vector2(750, 350)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in Scenes.ISLANDS.size():
		var island := Button.new()
		island.add_theme_font_override("font", FONT)
		island.add_theme_font_size_override("font_size", 24)
		island.add_theme_color_override("font_color", GOLD)
		island.add_theme_color_override("font_disabled_color", Color("#f0d3c6"))
		var transparent := StyleBoxEmpty.new()
		transparent.content_margin_top = 125
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			island.add_theme_stylebox_override(state, transparent)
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

func layout_nodes() -> void:
	var lane := size.x / island_buttons.size()
	for index in island_buttons.size():
		var center := island_center(index)
		var island := island_buttons[index]
		island.position = center - Vector2(lane * .46, 78)
		island.size = Vector2(lane * .92, 240)
	queue_redraw()

func island_center(index: int) -> Vector2:
	return Vector2(size.x * (.24 if index == 0 else .76), size.y * (.48 if index == 0 else .30))

func _draw() -> void:
	if unlocked.is_empty():
		return
	draw_sky()
	for index in range(1, island_buttons.size()):
		draw_route(island_center(index - 1), island_center(index), unlocked[index])
	for index in island_buttons.size():
		draw_island(island_center(index), index)

func draw_sky() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_colored_polygon(PackedVector2Array([bounds.position, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		Color("#35254a"))
	draw_rect(Rect2(4, 4, size.x - 8, size.y - 8), Color("#a6728d"), false, 2.0)
	for index in 20:
		var star := Vector2(size.x * fposmod(.12 + .38197 * index, 1.0),
			22 + (size.y - 60) * fposmod(.28 + .61803 * index, 1.0))
		draw_circle(star, 2.5 if index % 4 == 0 else 1.4, Color("#e9bdd3"), true, -1, true)
	for index in 5:
		var center := Vector2(size.x * (.12 + .19 * index), size.y * (.20 + .07 * (index % 3)))
		for puff in 3:
			draw_circle(center + Vector2(24 * puff, -7 * (puff % 2)), 23.0 - 3.0 * puff,
				Color("#a989ad38"), true, -1, true)

func draw_route(left: Vector2, right: Vector2, available: bool) -> void:
	var route := PackedVector2Array()
	for step in range(33):
		var fraction := step / 32.0
		route.append(left.lerp(right, fraction) + Vector2.DOWN * sin(TAU * fraction) * 38.0)
	draw_polyline(route, Color("#241832"), 17.0, true)
	draw_polyline(route, Color("#86565a") if available else Color("#67516f"), 10.0, true)
	for index in range(2, 31, 2):
		draw_circle(route[index], 4.0, GOLD if available else Color("#b292b3"), true, -1, true)

func draw_island(center: Vector2, index: int) -> void:
	var available := unlocked[index]
	var current: bool = Scenes.ISLANDS[index][1] == current_section
	var focused := island_buttons[index].has_focus() or island_buttons[index].is_hovered()
	var canopy := Color("#85c989") if index == 0 else Color("#f9ac72")
	if not available:
		canopy = Color("#a97f9d")
	var rim := Color("#71ecd1") if current else GOLD
	if focused or current:
		draw_circle(center, 63.0, Color(rim, .17), true, -1, true)
		draw_arc(center, 62.0, 0, TAU, 56, rim, 3.0, true)
	draw_set_transform(center)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-93, 1), Vector2(91, 1), Vector2(67, 21), Vector2(33, 30),
		Vector2(3, 63), Vector2(-25, 47), Vector2(-65, 32),
	]), ROCK)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-76, 8), Vector2(-28, 12), Vector2(3, 63), Vector2(-25, 47), Vector2(-65, 32),
	]), ROCK.lightened(.22))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-93, 1), Vector2(-58, -18), Vector2(-11, -14),
		Vector2(27, -24), Vector2(62, -16), Vector2(91, 1),
		Vector2(52, 14), Vector2(-32, 15),
	]), canopy)
	draw_rect(Rect2(35, 7, 13, 31), Color("#91d7ef") if available else Color("#b994b7"))
	draw_rect(Rect2(39, 9, 4, 22), Color("#d0f7fa") if available else Color("#d9b9d5"))
	draw_circle(Vector2(0, -16), 25, Color("#2c203f"), true, -1, true)
	draw_arc(Vector2(0, -16), 24, 0, TAU, 40, rim if available else Color("#ffae90"), 3, true)
	if not available:
		draw_arc(Vector2(0, -22), 8.0, PI, TAU, 16, GOLD, 3.5, true)
		draw_rect(Rect2(-11, -22, 22, 15), GOLD)
	elif current:
		draw_colored_polygon(PackedVector2Array([Vector2(0, -30), Vector2(10, -16),
			Vector2(0, -2), Vector2(-10, -16)]), rim)
	else:
		draw_circle(Vector2(0, -16), 10, rim, true, -1, true)
	draw_set_transform(Vector2.ZERO)
