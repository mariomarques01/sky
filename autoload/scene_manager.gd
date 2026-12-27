extends Node

const Style = preload("res://ui/hud_style.gd")
var curtain: CanvasLayer

const ISLANDS := [
	["Jardins Celestiais", "Jardins", "res://worlds/world_01/level_01/World_01_Level_01.tscn"],
	["Ilhas do Ocaso", "Ocaso", "res://worlds/world_01/level_02/World_01_Level_02.tscn"],
]

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS

func is_island_unlocked(index: int) -> bool:
	return index == 0 or bool(Save.data.get_value(ISLANDS[index - 1][1], "concluido", false))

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
	open_level(await load_level(ISLANDS[index][2]))
	await get_tree().scene_changed
	lower_curtain()

func load_level(path: String) -> PackedScene:
	if OS.has_feature("web") or ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return load(path) as PackedScene
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	return ResourceLoader.load_threaded_get(path) as PackedScene

func raise_curtain(destination: String) -> void:
	curtain = CanvasLayer.new()
	curtain.layer = 100
	add_child(curtain)
	var veil := ColorRect.new()
	veil.color = Color("#21132a")
	curtain.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := Label.new()
	message.text = "Viajando para\n" + destination
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Style.label(message, 56, Color("#ffe4a7"))
	veil.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func lower_curtain() -> void:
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

func advance() -> void:
	if Game.complete:
		travel(Game.level.next_island)

func open_level(next_level: PackedScene) -> void:
	Save.flush()
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().change_scene_to_packed.call_deferred(next_level)
