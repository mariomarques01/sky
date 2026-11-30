extends Node3D

@onready var contact: Area3D = $Contact

func _ready() -> void:
	# The pennant sits behind the path. Its trigger follows the playable plane.
	contact.top_level = true
	contact.global_position = Vector3(global_position.x, global_position.y, 0)

func _physics_process(_dt: float) -> void:
	for body: Node3D in contact.get_overlapping_bodies():
		if body.is_in_group(&"player") and body.is_rolling():
			break_apart(signf((body as CharacterBody3D).velocity.x))
			return

func break_apart(direction: float) -> void:
	set_physics_process(false)
	contact.set_deferred("monitoring", false)
	Audio.play(&"crate", -8.0)
	var collapse := create_tween()
	collapse.tween_property($Visual, "rotation:z", -direction * 1.15, .24)
	collapse.parallel().tween_property($Visual, "position", Vector3(direction * .35, -.52, .05), .24)
	collapse.parallel().tween_property($Visual, "scale", Vector3(.42, .1, .42), .24)
	collapse.tween_callback(queue_free)
