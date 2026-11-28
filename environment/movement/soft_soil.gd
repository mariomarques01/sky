extends StaticBody3D

@export var reward: PackedScene
var opened := false

func take_ground_pound(_player: CharacterBody3D) -> void:
	if opened or not Powers.has(&"escavar"):
		return
	opened = true
	$Collision.set_deferred("disabled", true)
	$Visual.hide()
	Audio.play(&"crate")
	if reward:
		var prize := reward.instantiate() as Node3D
		prize.position = position + Vector3.UP * .55
		get_parent().add_child.call_deferred(prize)
