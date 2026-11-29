extends Node
func restart() -> void:
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func advance() -> void:
	if not Game.complete or not Game.level.next_level:
		return
	var next_level := Game.level.next_level
	Game.cancel_hit_stop()
	Audio.stop_all()
	get_tree().paused = false
	get_tree().change_scene_to_packed.call_deferred(next_level)
