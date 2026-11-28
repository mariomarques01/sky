extends SubViewport

static var pending: SubViewport
var staged_resources: Dictionary = {}
var camera := Camera3D.new()

static func stage(source: Node3D, resource_key: Resource) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(pending):
		pending = new()
		source.get_tree().root.add_child.call_deferred(pending)
	pending._stage(source, resource_key)

func _init() -> void:
	size = Vector2i(128, 128)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	add_child(DirectionalLight3D.new())

func _stage(source: Node3D, resource_key: Resource) -> void:
	if staged_resources.has(resource_key):
		return
	var visual := source.duplicate(0) as Node3D
	visual.position = Vector3.RIGHT * staged_resources.size() * 4.0
	visual.show()
	add_child(visual)
	staged_resources[resource_key] = true
	camera.size = 4.0 * staged_resources.size()
	camera.position = Vector3(visual.position.x * .5, .5, 6)

func _ready() -> void:
	pending = null
	for particles: CPUParticles3D in find_children("*", "CPUParticles3D", true, false):
		particles.restart()
	for frame in 3:
		await RenderingServer.frame_post_draw
	queue_free()
