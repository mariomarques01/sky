extends MeshInstance3D

const REACH := 2.8
var ray := PhysicsRayQueryParameters3D.new()
@onready var player := get_parent() as CharacterBody3D
@onready var tint := material_override as ShaderMaterial

func _ready() -> void:
	top_level = true
	ray.exclude = [player.get_rid()]
	ray.collision_mask = player.collision_mask
	hide()

func _physics_process(_dt: float) -> void:
	if player.recovery > 0.0 or is_instance_valid(player.cannon) or is_instance_valid(player.ledge):
		hide()
		return
	var feet := player.global_position
	var point := feet
	var normal := player.get_floor_normal()
	var height := 0.0
	if not player.is_on_floor():
		ray.from = feet + Vector3.UP * .04
		ray.to = feet - Vector3.UP * REACH
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			hide()
			return
		point = hit.position
		normal = hit.normal
		height = maxf(0.0, feet.y - point.y)
	var radius := lerpf(.94, .54, height / REACH)
	var align := Basis(Quaternion(Vector3.UP, normal))
	global_transform = Transform3D(align.scaled(Vector3.ONE * radius), point + normal * .027)
	tint.set_shader_parameter(&"opacity", [.32, .42, .49][player.quality] * (1.0 - height / REACH))
	if not visible:
		reset_physics_interpolation()
		show()
