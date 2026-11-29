extends Node3D

@onready var ring := $Ring as MeshInstance3D
@onready var chips := $Chips as CPUParticles3D
var animation: Tween

func play(point: Vector3, normal: Vector3, grass: bool, low: bool) -> void:
	if animation:
		animation.kill()
	global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), point + normal * .095)
	var color := Color("#edf8b0") if grass else Color("#ffe0a1")
	var ring_material := ring.material_override as StandardMaterial3D
	var chip_material := chips.material_override as StandardMaterial3D
	chip_material.albedo_color = Color("#b3c268") if grass else Color("#c7a181")
	ring_material.albedo_color = Color(color, .97)
	chips.amount = 5 if low else 12
	chips.restart()
	ring.scale = Vector3(.74, .64, .74)
	ring.show()
	animation = create_tween().set_ignore_time_scale().set_parallel()
	animation.tween_property(ring, "scale", Vector3(3.55, .45, 3.55), .46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(ring_material, "albedo_color:a", 0.0, .46)
	animation.chain().tween_callback(ring.hide)
