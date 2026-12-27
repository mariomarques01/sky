extends VBoxContainer

## End of the island: the stars land one by one over the numbers of the run.
const Style = preload("res://ui/hud_style.gd")
const STAR_FULL := preload("res://ui/hud_art/star_full.svg")
const STAR_EMPTY := preload("res://ui/hud_art/star_empty.svg")

var rows: Array = []
var rating := ""
var star_row := HBoxContainer.new()
var grid := GridContainer.new()
var labels: Array[Label] = []
var stars: Array[TextureRect] = []
var text: String:
	get:
		var lines := PackedStringArray()
		for row: Array in rows:
			lines.append("%s · %s" % [row[1], row[2]])
		lines.append("Estrelas · " + rating)
		return "\n".join(lines)

func _init() -> void:
	add_theme_constant_override("separation", 14)
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 10)
	add_child(star_row)
	for index in 3:
		var star := Style.icon(STAR_EMPTY, 96 if index != 1 else 120)
		star.size_flags_vertical = Control.SIZE_SHRINK_END
		star_row.add_child(star)
		stars.append(star)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)

func show_rows(new_rows: Array, earned: int) -> void:
	rows = new_rows
	rating = "★".repeat(earned) + "☆".repeat(3 - earned)
	labels.clear()
	for old in grid.get_children():
		grid.remove_child(old)
		old.queue_free()
	for row: Array in rows:
		var chip := PanelContainer.new()
		var face := Style.panel(Color("#1a1b25e0"), Color("#5c4a36"), 18)
		face.set_border_width_all(2)
		face.content_margin_left = 14
		face.content_margin_right = 18
		face.content_margin_top = 8
		face.content_margin_bottom = 8
		chip.add_theme_stylebox_override("panel", face)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(chip)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		chip.add_child(line)
		line.add_child(Style.icon(row[0], 44))
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Style.label(name_label, 26, Style.CREAM, false)
		line.add_child(name_label)
		var value := Label.new()
		value.text = row[2]
		Style.label(value, 34, Style.GOLD)
		line.add_child(value)
		labels.append_array([name_label, value])
	for index in 3:
		var star := stars[index]
		star.texture = STAR_EMPTY
		if index < earned:
			land(star, .35 + .28 * index)

func land(star: TextureRect, delay: float) -> void:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_IDLE).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(delay)
	tween.tween_callback(func():
		star.texture = STAR_FULL
		star.pivot_offset = star.size * .5
		star.scale = Vector2.ONE * 2.1
		star.modulate = Color(1.8, 1.7, 1.3)
		Audio.play(&"coin"))
	tween.tween_property(star, "scale", Vector2.ONE, .3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(star, "modulate", Color.WHITE, .3)

func fit(px: int, column_count: int) -> void:
	grid.columns = column_count
	for index in labels.size():
		labels[index].add_theme_font_size_override("font_size", px if index % 2 == 0 else roundi(px * 1.3))
