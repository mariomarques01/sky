extends StaticBody3D

const WoodBurst = preload("res://environment/effects/WoodBurst.tscn")

@export var prize: PackedScene = preload("res://collectibles/Coin.tscn")
var broken := false

func break_from_above(contact: KinematicCollision3D, descending_in_air: bool) -> bool:
	if broken:
		return false
	var up_normal := contact.get_normal().y
	if up_normal <= .7:
		# A rounded capsule can glance off the top edge without registering a floor.
		var box := $Collision.shape as BoxShape3D
		var top: float = $Collision.position.y + box.size.y * .5
		var hit_height := to_local(contact.get_position()).y
		if not descending_in_air or up_normal <= .001 or absf(hit_height - top) > .01:
			return false
	take_movement_hit()
	return true

func take_movement_hit() -> void:
	if broken:
		return
	broken = true
	$Collision.set_deferred("disabled", true)
	Audio.play(&"crate")
	var crush := create_tween()
	crush.tween_property($Visual, "scale", Vector3(1.10, 0.62, 1.08), 0.075)
	crush.tween_callback(_shatter)

func _shatter() -> void:
	var reward := prize.instantiate() as Area3D
	reward.position = position + Vector3.UP * 0.72
	get_parent().add_child(reward)

	var burst := WoodBurst.instantiate() as Node3D
	burst.position = position + Vector3(0, 0.52, 0.24)
	get_parent().add_child(burst)
	queue_free()
