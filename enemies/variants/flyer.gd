extends "res://enemies/mushroom/patrol.gd"

@export var amplitude := Vector2(1.35, .48)
@onready var origin := position

func advance_patrol(dt: float) -> void:
	var can_chase := update_pursuit(dt, speed > 0.0 and sees_player(3.6, 1.65))
	if pursuing:
		if can_chase:
			var destination := (get_parent() as Node3D).to_local(player.global_position)
			destination.x = clampf(destination.x, origin.x - absf(amplitude.x) - CHASE_MARGIN,
				origin.x + absf(amplitude.x) + CHASE_MARGIN)
			destination.y = clampf(destination.y + .24, origin.y - absf(amplitude.y), origin.y + 1.0)
			destination.z = origin.z
			var next := position.move_toward(destination, 2.5 * dt)
			var lift := Vector3.UP * .18
			var parent := get_parent() as Node3D
			if clear_path(global_position + lift, parent.to_global(next) + lift):
				position = next
		return
	var route := origin + Vector3(amplitude.x * sin(clock * speed), amplitude.y * sin(2 * clock * speed), 0)
	position = position.move_toward(route, maxf(2.8, absf(speed) * (absf(amplitude.x) + 2.0 * absf(amplitude.y))) * dt)

func animate_motion(dt: float) -> void:
	super.animate_motion(dt)
	var flutter := sin(clock * (17.0 if pursuing else 10.0))
	visual.position.y += .055 * flutter * minf(dt * 16.0, 1.0)
	visual.rotation.z += .035 * flutter * minf(dt * 12.0, 1.0)

func turn_cue() -> float:
	if pursuing or is_zero_approx(speed) or is_zero_approx(amplitude.x):
		return 0.0
	var phase := clock * absf(speed)
	var angle_to_turn := fposmod(PI * .5 - phase, PI)
	return clampf(1.0 - angle_to_turn / (absf(speed) * ANTICIPATION), 0.0, 1.0)

func contact_player(body: CharacterBody3D) -> void:
	if is_stomp(body):
		defeat(body, true)
	else:
		prepare_attack(body)
