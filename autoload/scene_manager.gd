extends Node

const Style = preload("res://ui/hud_style.gd")
const CURTAIN_ART = preload("res://ui/title/splash.webp")
const ShaderWarmup = preload("res://environment/effects/shader_warmup.gd")
const LOAD_BUDGET_MSEC := 10
var curtain: CanvasLayer
var meter: ProgressBar
var levels: Dictionary[String, PackedScene] = {}
var ready_levels: Dictionary[String, bool] = {}
var preparing := false
var map_requested := false
var loaded_parts: Dictionary[String, Resource] = {}

const ISLANDS := [
	["Jardins Celestiais", "Jardins", "res://worlds/world_01/level_01/World_01_Level_01.tscn"],
	["Ilhas do Ocaso", "Ocaso", "res://worlds/world_01/level_02/World_01_Level_02.tscn"],
]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	# Finishing an island unlocks the next one, so it loads behind the result screen.
	Game.finished.connect(prepare_islands)

func is_island_unlocked(index: int) -> bool:
	return index == 0 or bool(Save.data.get_value(ISLANDS[index - 1][1], "concluido", false))

## Loads the islands the player can open while the menu is on screen.
func prepare_islands() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for index in ISLANDS.size():
		if is_instance_valid(curtain):
			return
		if is_island_unlocked(index):
			await prepare_level(ISLANDS[index][2])

func travel(index: int) -> void:
	if index < 0 or index >= ISLANDS.size() or not is_island_unlocked(index):
		return
	if curtain:
		return
	raise_curtain(ISLANDS[index][0])
	# Let the curtain reach the screen before a load that can block the main thread.
	if DisplayServer.get_name() != "headless":
		for frame in 2:
			await RenderingServer.frame_post_draw
	open_level(await prepare_level(ISLANDS[index][2]))
	await get_tree().scene_changed
	lower_curtain()

## Only one island loads at a time, and a trip started midway picks up the same work.
func prepare_level(path: String) -> PackedScene:
	while preparing and not ready_levels.has(path):
		await get_tree().process_frame
	if ready_levels.has(path):
		return levels[path]
	preparing = true
	var level := await load_level(path)
	if DisplayServer.get_name() != "headless":
		var warmup := ShaderWarmup.new()
		add_child(warmup)
		warmup.collect(level, loaded_parts.values())
		await warmup.compile(func(amount: float) -> void: _show_progress(lerpf(.5, 1.0, amount)),
			func() -> bool: return is_instance_valid(curtain))
	ready_levels[path] = true
	preparing = false
	return level

## Loads one resource at a time between frames, because the web build has no threads.
func load_level(path: String) -> PackedScene:
	if levels.has(path):
		return levels[path]
	if DisplayServer.get_name() == "headless":
		levels[path] = load(path)
		return levels[path]
	var queue: Array[String] = []
	_queue_dependencies(path, queue, {})
	var frame_start := Time.get_ticks_msec()
	for step in queue.size():
		if not loaded_parts.has(queue[step]):
			loaded_parts[queue[step]] = load(queue[step])
		if Time.get_ticks_msec() - frame_start >= LOAD_BUDGET_MSEC:
			_show_progress(.5 * float(step + 1) / queue.size())
			await get_tree().process_frame
			frame_start = Time.get_ticks_msec()
	levels[path] = loaded_parts[path]
	return levels[path]

## Lists every resource after the ones it depends on.
func _queue_dependencies(path: String, queue: Array[String], seen: Dictionary) -> void:
	if seen.has(path):
		return
	seen[path] = true
	for dependency in ResourceLoader.get_dependencies(path):
		var reference := dependency.get_slice("::", 0)
		var target := dependency.get_slice("::", 2) if dependency.contains("::") else dependency
		if reference.begins_with("uid://") and ResourceUID.has_id(ResourceUID.text_to_id(reference)):
			target = ResourceUID.get_id_path(ResourceUID.text_to_id(reference))
		if ResourceLoader.exists(target):
			_queue_dependencies(target, queue, seen)
	queue.append(path)

func _show_progress(amount: float) -> void:
	if is_instance_valid(meter):
		meter.value = maxf(meter.value, amount)

func raise_curtain(destination: String) -> void:
	curtain = CanvasLayer.new()
	curtain.layer = 100
	add_child(curtain)
	var veil := ColorRect.new()
	veil.color = Color("#21132a")
	curtain.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = CURTAIN_ART
	art.modulate = Color(.5, .42, .58)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	veil.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	veil.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	center.add_child(stack)
	var message := Label.new()
	var lead := Label.new()
	lead.text = "Viajando para"
	lead.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.label(lead, 34, Style.CREAM, false)
	stack.add_child(lead)
	message.text = destination
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.label(message, 76, Style.GOLD)
	stack.add_child(message)
	meter = ProgressBar.new()
	meter.custom_minimum_size = Vector2(620, 30)
	meter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	meter.max_value = 1.0
	meter.step = 0.0
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background", Style.panel(Color("#351a30"), Color("#f5ad5a"), 15))
	meter.add_theme_stylebox_override("fill", Style.panel(Color("#ffbb32"), Color("#ffe39b"), 15))
	stack.add_child(meter)

func lower_curtain() -> void:
	# The first frames compile the island's shaders. Keep them behind the curtain.
	if DisplayServer.get_name() != "headless":
		for frame in 3:
			await RenderingServer.frame_post_draw
	var closing := curtain
	curtain = null
	var fade := closing.create_tween()
	fade.tween_property(closing.get_child(0), "modulate:a", 0.0, .3)
	fade.tween_callback(closing.queue_free)

func restart() -> void:
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

## Leaves the island and opens the map right away.
func open_map() -> void:
	if curtain:
		return
	map_requested = true
	Save.flush()
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred("res://ui/title/title_screen.tscn")

func advance() -> void:
	if Game.complete:
		travel(Game.level.next_island)

func open_level(next_level: PackedScene) -> void:
	Save.flush()
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().change_scene_to_packed.call_deferred(next_level)
