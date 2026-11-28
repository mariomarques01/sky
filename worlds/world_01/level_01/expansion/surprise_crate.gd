extends StaticBody3D

const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const WoodBurst = preload("res://environment/effects/WoodBurst.tscn")

@export var prize: PackedScene = preload("res://collectibles/Coin.tscn")
var broken := false
var reward: Area3D
var burst: Node3D

func _ready() -> void:
	reward = prize.instantiate() as Area3D
	reward.position = Vector3.UP * .72
	reward.monitoring = false
	reward.hide()
	add_child(reward)
	reward.set_process(false)

	burst = WoodBurst.instantiate() as Node3D
	burst.position = Vector3(0, .52, .24)
	burst.autoplay = false
	burst.hide()
	add_child(burst)

	RenderWarmup.stage(reward.get_node("Visual"), prize)
	RenderWarmup.stage(burst, WoodBurst)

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
	var parent := get_parent()
	reward.reparent(parent)
	reward.show()
	reward.set_process(true)
	reward.set_deferred("monitoring", true)

	burst.reparent(parent)
	burst.play()
	queue_free()
