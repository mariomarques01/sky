extends StaticBody3D

const WoodBurst = preload("res://environment/effects/WoodBurst.tscn")

@export var roll_only := false

var broken := false

func take_movement_hit() -> void:
	if not roll_only:
		shatter()

func take_roll_hit() -> void:
	shatter()

func shatter() -> void:
	if broken:
		return
	broken = true
	$Collision.set_deferred("disabled", true)
	Audio.play(&"crate")
	var animation := create_tween()
	animation.tween_property($Mesh, "scale", Vector3(1.1, 0.62, 1.08), .075)
	animation.tween_callback(_shatter)

func _shatter() -> void:
	var burst := WoodBurst.instantiate() as Node3D
	burst.position = position + Vector3.BACK * 0.24
	get_parent().add_child(burst)
	queue_free()
