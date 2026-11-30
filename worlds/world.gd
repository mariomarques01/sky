extends Node3D

const LevelDefinition = preload("res://worlds/level_definition.gd")
const TERRAIN_SHADER = preload("res://shaders/terrain.gdshader")
const CASCADE_STONE_LOW = preload("res://shaders/cascade_stone_low.gdshader")
const Pickup = preload("res://collectibles/pickup.gd")

@export var level := LevelDefinition.new()

var clock := 0.0
var quality := 1
var cascade_terrain: ShaderMaterial
var waterfall_materials: Array[ShaderMaterial] = []
var cascade_models: Array[MeshInstance3D] = []
var profile_details: Array[Node3D] = []
var high_profile_details: Array[Node3D] = []
var mist: CPUParticles3D
@onready var player := get_node_or_null(level.player) as CharacterBody3D
@onready var camera := get_node_or_null(level.camera) as Camera3D
@onready var guardian := get_node_or_null(level.boss) as Node3D
@onready var sun := get_node_or_null(level.sun) as DirectionalLight3D
@onready var bridge := get_node_or_null(level.bridge_planks) as Node3D
@onready var butterflies := get_node_or_null(level.butterflies)
var butterfly_nodes: Array[Node] = []
@onready var boss_position := guardian.global_position if guardian else Vector3.ZERO
@onready var water_source := get_node_or_null(level.primary_waterfall) as Node3D
@onready var spray := get_node_or_null(level.cascade_spray) as CPUParticles3D
@onready var motes := get_node_or_null(level.motes) as CPUParticles3D

func _enter_tree() -> void:
	Game.configure_level(level)

func _ready() -> void:
	if butterflies:
		butterfly_nodes = butterflies.get_children()
	var treasure_ids: Array[String] = []
	for treasure in get_tree().get_nodes_in_group("level_treasure"):
		if is_ancestor_of(treasure) and not treasure_ids.has(treasure.persistent_id):
			treasure_ids.append(treasure.persistent_id)
	Powers.carrot_ids.clear()
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		if is_ancestor_of(carrot) and not Powers.carrot_ids.has(carrot.persistent_id):
			Powers.carrot_ids.append(carrot.persistent_id)
	Game.begin(treasure_ids, level)
	Audio.configure_stage_audio(level.music_loop, level.music_intensity, level.ambient_wind, level.ambient_water)
	if level.music_loop:
		Audio.play_stage_music(level.music_intro, level.music_loop)
	else:
		Audio.stop_music()
	for path in level.low_profile_hidden:
		var detail := get_node_or_null(path) as Node3D
		if detail:
			profile_details.append(detail)
	for detail: Node3D in get_tree().get_nodes_in_group(&"high_profile_detail"):
		if is_ancestor_of(detail):
			high_profile_details.append(detail)
	decorate()
	if player:
		player.position = Game.checkpoint
		player.reset_physics_interpolation()
	set_quality(int(Save.data.get_value("video", "perfil", 1)))

func _exit_tree() -> void:
	Audio.stop_music()
	Audio.clear_stage_audio()

func set_quality(value: int) -> void:
	quality = clampi(value, 0, 2)
	var full_detail := quality > 0
	get_viewport().scaling_3d_scale = [0.65, 0.82, 1.0][quality]
	if player:
		player.set_quality(quality)
	if camera:
		camera.quality = quality
	if sun:
		sun.shadow_enabled = full_detail
		sun.directional_shadow_max_distance = 18 if quality == 1 else 35
	for detail in profile_details:
		detail.visible = full_detail
	for detail in high_profile_details:
		detail.visible = quality == 2
	if motes:
		motes.emitting = full_detail
	if mist:
		mist.emitting = full_detail
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		if is_ancestor_of(carrot):
			carrot.apply_quality(not full_detail)
	for material in waterfall_materials:
		material.set_shader_parameter(&"simple", not full_detail)
	if spray:
		spray.process_mode = Node.PROCESS_MODE_INHERIT if full_detail else Node.PROCESS_MODE_DISABLED
		spray.amount = 7 if quality == 1 else 12
		spray.emitting = full_detail
		spray.visible = full_detail
	if cascade_terrain:
		cascade_terrain.shader = TERRAIN_SHADER if full_detail else CASCADE_STONE_LOW
	for model in cascade_models:
		model.lod_bias = 1.0 if full_detail else 0.45

func _process(dt: float) -> void:
	clock += dt
	if not Game.complete:
		Game.run_time += dt
	if bridge:
		bridge.position.y = sin(clock * 1.8) * .019
	for butterfly: Node3D in butterfly_nodes:
		butterfly.position.y = 1.9 + sin(clock * 1.6 + butterfly.position.x) * .32
		butterfly.rotation.y = sin(clock * 2 + butterfly.position.x) * .7
		butterfly.scale.x = .45 + .5 * absf(sin(clock * 10))
	if player:
		var intensity := 0.0
		if is_instance_valid(guardian) and not guardian.defeated and level.boss_approach_distance > 0:
			var distance := player.global_position.distance_to(boss_position)
			intensity = 1.0 - smoothstep(7.5, maxf(7.6, level.boss_approach_distance), distance)
		Audio.set_music_intensity(intensity)
		if water_source and level.water_audible_distance > 0:
			var distance := player.global_position.distance_to(water_source.global_position)
			Audio.set_water_proximity(1.0 - smoothstep(0.0, level.water_audible_distance, distance))

func decorate() -> void:
	var wind := ShaderMaterial.new()
	wind.shader = preload("res://shaders/vegetation.gdshader")
	var terrain := ShaderMaterial.new()
	terrain.shader = TERRAIN_SHADER
	cascade_terrain = terrain.duplicate() as ShaderMaterial
	var vegetation := get_node_or_null(level.vegetation)
	if vegetation:
		var flowers := preload("res://environment/Blossoms.glb").instantiate()
		var model := flowers.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var blossom_mesh := model.mesh.duplicate() as Mesh
		for surface in blossom_mesh.get_surface_count():
			var original := blossom_mesh.surface_get_material(surface)
			blossom_mesh.surface_set_material(surface, wind if original.resource_name == "Foliage" else terrain)
		for border: MultiMeshInstance3D in vegetation.find_children("*", "MultiMeshInstance3D", false, false):
			border.multimesh = border.multimesh.duplicate() as MultiMesh
			border.multimesh.mesh = blossom_mesh
		flowers.free()
	var cascades := get_node_or_null(level.cascades)
	for model: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var in_cascades := cascades != null and cascades.is_ancestor_of(model)
		if in_cascades:
			cascade_models.append(model)
		if not model.mesh:
			continue
		for surface in model.mesh.get_surface_count():
			var material := model.mesh.surface_get_material(surface)
			if material and material.resource_name == "Stone":
				model.set_surface_override_material(surface, cascade_terrain if in_cascades else terrain)
			elif material and material.resource_name == "Foliage":
				model.set_surface_override_material(surface, wind)
	var water := get_node_or_null(level.water) as MeshInstance3D
	var water_material: ShaderMaterial
	if water and water.material_override is ShaderMaterial:
		water_material = water.material_override.duplicate() as ShaderMaterial
		water.material_override = water_material
		waterfall_materials.append(water_material)
	var scenery := get_node_or_null(level.scenery)
	var pickups: Array[Node] = []
	var pickup_container := get_node_or_null(level.pickups)
	if pickup_container:
		pickups.assign(pickup_container.get_children())
	if scenery:
		for item in scenery.find_children("*", "Area3D", true, true):
			if item is Pickup:
				pickups.append(item)
		for waterfall: MeshInstance3D in scenery.find_children("Waterfall*", "MeshInstance3D", true, false):
			if waterfall.get("curtain_opacity") and waterfall.material_override is ShaderMaterial:
				waterfall_materials.append(waterfall.material_override)
			elif water_material:
				waterfall.material_override = water_material
	var amber := ShaderMaterial.new()
	amber.shader = preload("res://shaders/crystal.gdshader")
	var azure := amber.duplicate() as ShaderMaterial
	azure.set_shader_parameter("hue", Color("#29bafa"))
	for item in pickups:
		if item is Pickup and not item.reward:
			for part: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
				part.material_override = azure if item.kind == 2 else amber
	var mist_parent := get_node_or_null(level.mist_parent)
	if mist_parent:
		mist = preload("res://environment/effects/sparkles.gd").new()
		mist.name = "Mist"
		mist.continuous = true
		mist.tint = Color("#c4edff")
		mist.position = level.mist_position
		mist_parent.add_child(mist)
