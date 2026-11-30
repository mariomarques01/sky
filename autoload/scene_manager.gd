extends Node

const ISLANDS := [
	["Jardins Celestiais", "Jardins", "res://worlds/world_01/level_01/World_01_Level_01.tscn"],
	["Ilhas do Ocaso", "Ocaso", "res://worlds/world_01/level_02/World_01_Level_02.tscn"],
]

func is_island_unlocked(index: int) -> bool:
	return index == 0 or bool(Save.data.get_value(ISLANDS[index - 1][1], "concluido", false))

func travel(index: int) -> void:
	if index < 0 or index >= ISLANDS.size() or not is_island_unlocked(index):
		return
	open_level(load(ISLANDS[index][2]) as PackedScene)

func restart() -> void:
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func advance() -> void:
	if not Game.complete or not Game.level.next_level:
		return
	open_level(Game.level.next_level)

func open_level(next_level: PackedScene) -> void:
	Save.flush()
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().change_scene_to_packed.call_deferred(next_level)
