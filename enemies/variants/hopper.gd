extends "res://enemies/mushroom/patrol.gd"

## Slime saltador: agacha para avisar, pula na direção do jogador e descansa.

const CROUCH := .34
const REST := .75
const EAGER_REST := .38
const HOP_TIME := .72

@export var hop_height := 1.5
@export var hop_length := 1.6
var phase := &"rest"
var phase_time := 0.0
var start := Vector3.ZERO
var landing_x := 0.0
@onready var ground_y := position.y

func advance_patrol(dt: float) -> void:
	phase_time += dt
	var hunting := sees_player(sight.x, sight.y)
	update_pursuit(dt, hunting)
	match phase:
		&"rest":
			if phase_time >= (EAGER_REST if hunting else REST):
				phase = &"crouch"
				phase_time = 0.0
		&"crouch":
			if phase_time >= CROUCH:
				start = position
				var side := float(direction)
				var reach := hop_length
				if hunting:
					# Lands on the player instead of always covering the same distance.
					var offset := face_player() + player.velocity.x * .2
					side = signf(offset) if not is_zero_approx(offset) else side
					reach = clampf(absf(offset), .4, hop_length * 1.4)
				landing_x = clampf(position.x + side * reach, limits.x, limits.y)
				if absf(landing_x - position.x) < .1:
					landing_x = clampf(position.x - side * hop_length, limits.x, limits.y)
				direction = 1 if landing_x >= position.x else -1
				phase = &"hop"
				phase_time = 0.0
				Audio.play_near(&"hop", global_position)
		&"hop":
			var progress := minf(phase_time / HOP_TIME, 1.0)
			position.x = lerpf(start.x, landing_x, progress)
			position.y = ground_y + 4.0 * hop_height * progress * (1.0 - progress)
			if progress >= 1.0:
				position.y = ground_y
				phase = &"rest"
				phase_time = 0.0

func animate_motion(dt: float) -> void:
	var squash := 0.0
	match phase:
		&"crouch": squash = .34 * clampf(phase_time / CROUCH, 0.0, 1.0)
		&"hop": squash = -.2 * cos(PI * minf(phase_time / HOP_TIME, 1.0))
		_: squash = .26 * exp(-phase_time * 9.0) * cos(phase_time * 17.0)
	if is_instance_valid(attack_target):
		squash += .16
	var blend := minf(dt * 20.0, 1.0)
	visual.scale = visual.scale.lerp(visual_scale * Vector3(1.0 + squash * .6, 1.0 - squash, 1.0 + squash * .6), blend)
	visual.rotation.z = lerpf(visual.rotation.z, -.14 * direction if phase == &"hop" else 0.0, blend)
	face_travel(dt)
