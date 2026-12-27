extends Area3D

## Flor-mola: lança o coelho ao toque de quem desce ou caminha sobre ela.

@export var launch_speed := 13.0
var cooldown := 0.0
@onready var visual := $Visual as Node3D

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if cooldown > 0.0 or Game.is_hit_stopped():
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and body.recovery <= 0.0 and body.velocity.y <= .1:
			launch(body)
			return

func launch(body: CharacterBody3D) -> void:
	cooldown = .3
	body.bounce(launch_speed)
	Audio.play(&"triple_jump", -5.0)
	Audio.vibrate(20)
	var squash := create_tween()
	visual.scale = Vector3(1.25, .45, 1.25)
	squash.tween_property(visual, "scale", Vector3(.86, 1.28, .86), .1)
	squash.tween_property(visual, "scale", Vector3.ONE, .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
