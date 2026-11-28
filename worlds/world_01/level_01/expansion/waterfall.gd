@tool
extends MeshInstance3D

const Curtain = preload("res://worlds/world_01/level_01/expansion/WaterfallCurtain.obj")

@export_range(0.0, 1.0) var curtain_opacity := 0.0

func _ready() -> void:
	if curtain_opacity > 0.0:
		mesh = Curtain
		var curtain_material := material_override.duplicate() as ShaderMaterial
		curtain_material.set_shader_parameter(&"curtain_opacity", curtain_opacity)
		material_override = curtain_material
