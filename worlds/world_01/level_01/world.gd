extends Node3D
@export var stage_music_intro: AudioStreamWAV
@export var stage_music_loop: AudioStreamWAV

const TERRAIN_SHADER = preload("res://shaders/terrain.gdshader")
const CASCADE_STONE_LOW = preload("res://shaders/cascade_stone_low.gdshader")

var clock := 0.0
var quality := 1
var cascade_terrain: ShaderMaterial
func _ready() -> void:
	var treasure_ids: Array[String] = []
	for treasure in get_tree().get_nodes_in_group("level_treasure"):
		if is_ancestor_of(treasure) and not treasure_ids.has(treasure.persistent_id):
			treasure_ids.append(treasure.persistent_id)
	Powers.carrot_ids.clear()
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		if is_ancestor_of(carrot) and not Powers.carrot_ids.has(carrot.persistent_id):
			Powers.carrot_ids.append(carrot.persistent_id)
	Game.begin(treasure_ids)
	Audio.play_stage_music(stage_music_intro, stage_music_loop)
	decorate()
	$Player.position = Game.checkpoint
	set_quality(int(Save.data.get_value("video","perfil",1)))
func set_quality(value: int) -> void:
	quality = clampi(value,0,2)
	get_viewport().scaling_3d_scale = [0.65,0.82,1.0][quality]
	$DirectionalLight3D.shadow_enabled = quality>0
	$DirectionalLight3D.directional_shadow_max_distance = 18 if quality==1 else 35
	$Background/FarClouds.visible = quality>0
	$Expansion/Scenery/FarClouds.visible = quality>0
	$Environment/Motes.emitting = quality>0
	$Environment/Mist.emitting = quality>0
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		if is_ancestor_of(carrot):
			carrot.apply_quality(quality == 0)
	var water := $Environment/Waterfalls/Falls0.material_override as ShaderMaterial
	water.set_shader_parameter("simple",quality==0)
	for waterfall: MeshInstance3D in $Expansion.find_children("Waterfall*", "MeshInstance3D", true, false):
		if waterfall.get("curtain_opacity"):
			waterfall.material_override.set_shader_parameter(&"simple", quality == 0)
		else:
			waterfall.material_override = water
	var cascades := $Expansion/CascadeRuins
	var full_detail := quality > 0
	for detail in ["WaterfallVeil", "CascadeShoulder", "WestWall/RearCourses", "WestWall/Moss", "EastWall/Moss"]:
		cascades.get_node(detail).visible = full_detail
	var spray := cascades.get_node("CascadeSpray") as CPUParticles3D
	spray.process_mode = Node.PROCESS_MODE_INHERIT if full_detail else Node.PROCESS_MODE_DISABLED
	spray.emitting = full_detail
	spray.visible = full_detail
	cascade_terrain.shader = TERRAIN_SHADER if full_detail else CASCADE_STONE_LOW
	for model: MeshInstance3D in cascades.find_children("*", "MeshInstance3D", true, false):
		model.lod_bias = 1.0 if full_detail else 0.45
func _process(dt: float) -> void:
	clock += dt
	if not Game.complete:
		Game.run_time += dt
	$Gameplay/WoodenBridge/Planks.position.y = sin(clock*1.8)*.019
	for butterfly: Node3D in $Environment/Butterflies.get_children():
		butterfly.position.y = 1.9+sin(clock*1.6+butterfly.position.x)*.32
		butterfly.rotation.y = sin(clock*2+butterfly.position.x)*.7
		butterfly.scale.x = .45+.5*absf(sin(clock*10))
func decorate() -> void:
	var flowers := preload("res://environment/Blossoms.glb").instantiate()
	var mesh := flowers.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	for border: MultiMeshInstance3D in $Environment/Vegetation.find_children("*","MultiMeshInstance3D",false,false):
		border.multimesh.mesh = mesh.mesh
	var wind := ShaderMaterial.new()
	wind.shader = preload("res://shaders/vegetation.gdshader")
	var terrain := ShaderMaterial.new()
	terrain.shader = TERRAIN_SHADER
	cascade_terrain = terrain.duplicate() as ShaderMaterial
	var cascades := $Expansion/CascadeRuins
	for surface in mesh.mesh.get_surface_count():
		var original := mesh.mesh.surface_get_material(surface)
		mesh.mesh.surface_set_material(surface,wind if original.resource_name=="Foliage" else terrain)
	flowers.free()
	for model: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if not model.mesh: continue
		for surface in model.mesh.get_surface_count():
			var mat := model.mesh.surface_get_material(surface)
			if mat and mat.resource_name == "Stone":
				model.set_surface_override_material(surface, cascade_terrain if cascades.is_ancestor_of(model) else terrain)
			elif mat and mat.resource_name == "Foliage":
				model.set_surface_override_material(surface,wind)
	var amber := ShaderMaterial.new()
	amber.shader = preload("res://shaders/crystal.gdshader")
	var azure := amber.duplicate() as ShaderMaterial
	azure.set_shader_parameter("hue",Color("#29bafa"))
	var pickups := $Gameplay/Collectibles.get_children()
	for item in $Expansion.find_children("*", "Area3D", true, true):
		if item.get_script() == preload("res://collectibles/pickup.gd"):
			pickups.append(item)
	for item: Area3D in pickups:
		for part: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
			if not item.get("reward"):
				part.material_override = azure if item.get("kind")==2 else amber
	var mist := preload("res://environment/effects/sparkles.gd").new()
	mist.name = "Mist"
	mist.continuous = true
	mist.tint = Color("#c4edff")
	mist.position = Vector3(11.4,-4.55,1.5)
	$Environment.add_child(mist)
