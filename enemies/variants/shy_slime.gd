extends "res://enemies/mushroom/patrol.gd"

const FLEE_DISTANCE := 2.7
const FLEE_SPEED := 2.2
@onready var home_x := position.x

func advance_patrol(dt: float) -> void:
	var destination := home_x
	if update_pursuit(dt, sees_player(FLEE_DISTANCE, 1.1)):
		var away := signf(global_position.x - player.global_position.x)
		destination = limits.x if away < 0.0 else limits.y
	elif pursuing:
		return
	var step := move_toward(position.x, destination, (FLEE_SPEED if pursuing else speed) * dt)
	if is_equal_approx(step, position.x):
		return
	direction = int(signf(step - position.x))
	var edge := $Edge as RayCast3D
	edge.position.x = direction * .48
	edge.force_raycast_update()
	var chest := global_position + Vector3.UP * .43
	if edge.is_colliding() and clear_path(chest, chest + Vector3.RIGHT * direction * .62):
		position.x = step
