extends Node

const DAMAGE_CONSUMES_POWER := false
@export var immunity := 1.25
var shield := 0.0
var crystal_guard := false
func _physics_process(delta: float) -> void:
	shield = maxf(0,shield-delta)
func hit() -> bool:
	if shield > 0 or get_parent().comet_time > 0.0:
		return false
	shield = immunity
	if crystal_guard:
		crystal_guard = false
		Audio.play(&"crystal_shell")
		return false
	if not (DAMAGE_CONSUMES_POWER and Powers.lose_latest()):
		Game.health -= 1
		Game.changed.emit()
	Audio.play(&"hurt")
	return true
func restore() -> void:
	crystal_guard = false
	Game.health = 3
	shield = immunity
	Game.changed.emit()
