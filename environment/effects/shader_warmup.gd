extends SubViewport

## Desenha cada material da fase num quadro minúsculo, com a luz e o céu dela.
## Assim os shaders compilam aos poucos no menu, e não todos no primeiro quadro do jogo.

# Scripts load these on their own, so the level scene does not list them.
const FOLDERS := ["res://shaders/", "res://environment/effects/"]
const EXTRAS := [
	"res://enemies/mushroom/GrumpyGloop.glb",
	"res://enemies/mushroom/slime_blink.gdshader",
	"res://enemies/boss/FallingShard.tscn",
	"res://enemies/boss/telegraph.gdshader",
	"res://enemies/boss/shockwave.gdshader",
	"res://environment/Horizon.glb",
	"res://environment/Meadow.glb",
	"res://environment/Blossoms.glb",
]
static var kept: Array[Resource] = []
var stage := Node3D.new()
var queue: Array[Node3D] = []
var seen: Dictionary = {}

func _init() -> void:
	size = Vector2i(64, 64)
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_3d = World3D.new()
	add_child(stage)

## Everything the scripts of a level draw, held in memory so its shaders stay compiled.
static func script_resources() -> Array[Resource]:
	var found: Array[Resource] = []
	var paths: Array = EXTRAS.duplicate()
	for folder: String in FOLDERS:
		for filename in ResourceLoader.list_directory(folder):
			if filename.get_extension() in ["tscn", "gdshader"]:
				paths.append(folder + filename)
	for path: String in paths:
		found.append(load(path))
	return found

func collect(level: PackedScene, parts: Array) -> void:
	kept = script_resources()
	var root := level.instantiate() as Node3D
	var quality := clampi(int(Save.data.get_value("video", "perfil", 1)), 0, 2)
	scaling_3d_scale = [0.65, 0.82, 1.0][quality]
	for surroundings: WorldEnvironment in root.find_children("*", "WorldEnvironment", true, false):
		world_3d.environment = surroundings.environment
	for light: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
		var sun := light.duplicate(0) as DirectionalLight3D
		sun.shadow_enabled = quality > 0
		stage.add_child(sun)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 8)
	camera.fov = 40.0
	stage.add_child(camera)
	camera.current = true
	_collect_visuals(root)
	root.free()
	for part in parts + kept:
		if part is Shader and part.get_mode() == Shader.MODE_SPATIAL:
			_queue_shader(part)
		elif part is PackedScene and (String(part.resource_path).ends_with(".glb") or part in kept):
			var model: Node = part.instantiate()
			_collect_visuals(model)
			model.free()

func _collect_visuals(root: Node) -> void:
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var materials: Array = [node.material_override, node.material_overlay, node.cast_shadow, node.get_class()]
		var mesh: Mesh
		if node is MeshInstance3D:
			mesh = node.mesh
			if mesh:
				for surface in mesh.get_surface_count():
					materials.append(node.get_active_material(surface))
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		elif node is CPUParticles3D:
			mesh = node.mesh
		if mesh == null:
			continue
		if not node is MeshInstance3D:
			for surface in mesh.get_surface_count():
				materials.append(mesh.surface_get_material(surface))
		var key := hash(materials.map(func(item: Variant) -> Variant: return item.get_instance_id() if item is Object else item))
		if seen.has(key):
			continue
		seen[key] = true
		var sample: GeometryInstance3D
		if node is MeshInstance3D:
			sample = MeshInstance3D.new()
			sample.mesh = mesh
			for surface in mesh.get_surface_count():
				sample.set_surface_override_material(surface, node.get_surface_override_material(surface))
		else:
			sample = _instanced(mesh)
		sample.material_override = node.material_override
		sample.material_overlay = node.material_overlay
		sample.cast_shadow = node.cast_shadow
		_queue_sample(sample, mesh)

func _queue_shader(shader: Shader) -> void:
	var material := ShaderMaterial.new()
	material.shader = shader
	var mesh := QuadMesh.new()
	mesh.material = material
	var single := MeshInstance3D.new()
	single.mesh = mesh
	_queue_sample(single, mesh)
	_queue_sample(_instanced(mesh), mesh)

func _instanced(mesh: Mesh) -> MultiMeshInstance3D:
	var sample := MultiMeshInstance3D.new()
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D.IDENTITY)
	sample.multimesh = copies
	return sample

func _queue_sample(sample: Node3D, mesh: Mesh) -> void:
	var bounds := mesh.get_aabb()
	var fit := 2.0 / maxf(bounds.get_longest_axis_size(), .01)
	sample.scale = Vector3.ONE * fit
	sample.position = -bounds.get_center() * fit
	queue.append(sample)

## Compiles the next materials. `hurried` tells whether the player is already waiting.
func compile(progress: Callable, hurried: Callable) -> void:
	var total := queue.size()
	var shown: Array[Node3D] = []
	while not queue.is_empty():
		for step in 4 if hurried.call() else 1:
			if queue.is_empty():
				break
			shown.append(queue.pop_back())
			stage.add_child(shown.back())
		await RenderingServer.frame_post_draw
		for sample in shown:
			sample.queue_free()
		shown.clear()
		progress.call(1.0 - float(queue.size()) / maxi(total, 1))
	queue_free()
