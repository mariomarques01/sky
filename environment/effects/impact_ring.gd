extends Node3D

@onready var ring := $Ring as MeshInstance3D
@onready var chips := $Chips as CPUParticles3D
var animation: Tween

func play(point: Vector3, normal: Vector3, grass: bool, low: bool) -> void:
	if animation:
		animation.kill()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), point + normal * .05)
	var color := Color("#d9d69b") if grass else Color("#d5b798")
	var ring_material := ring.material_override as StandardMaterial3D
	var chip_material := chips.material_override as StandardMaterial3D
	chip_material.albedo_color = Color("#838f50") if grass else Color("#93796a")
	ring_material.albedo_color = Color(color, .78)
	chips.amount = 3 if low else 7
	chips.restart()
	ring.scale = Vector3(.55, .4, .55)
	ring.show()
	animation = create_tween().set_ignore_time_scale().set_parallel()
	animation.tween_property(ring, "scale", Vector3(3.1, .24, 3.1), .30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(ring_material, "albedo_color:a", 0.0, .30)
	animation.chain().tween_callback(ring.hide)
