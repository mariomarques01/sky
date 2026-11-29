extends Node3D

const BOARD_COUNT := 5
const GRAVITY := 16.0
var autoplay := true
var boards: Array[MeshInstance3D] = []
var velocities: Array[Vector3] = []
var bounced := PackedByteArray()
var age := 0.0
var floor_y := -INF
var active_boards := 0
@onready var splinters := $Splinters as CPUParticles3D

func _ready() -> void:
	for index in BOARD_COUNT:
		var board := MeshInstance3D.new()
		board.mesh = $BoardTemplate.mesh
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(board)
		boards.append(board)
		velocities.append(Vector3.ZERO)
		bounced.append(0)
	set_physics_process(false)
	splinters.finished.connect(queue_free)
	if autoplay:
		play()

func play() -> void:
	var low := int(Save.data.get_value("video", "perfil", 1)) == 0
	active_boards = 3 if low else BOARD_COUNT
	splinters.amount = 6 if low else 13
	for index in BOARD_COUNT:
		var board := boards[index]
		board.visible = index < active_boards
		board.position = Vector3.ZERO
		board.rotation = Vector3.ZERO
		var spread := float(index) / (active_boards - 1) * 2.0 - 1.0
		velocities[index] = Vector3(spread * 2.6, 2.15 + .75 * absf(spread), .25 + .2 * (index % 2))
		bounced[index] = 0
	age = 0.0
	floor_y = -INF
	show()
	splinters.restart()
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	if age == 0.0:
		var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * .07,
			global_position + Vector3.DOWN * .95, 1)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not floor_hit.is_empty() and floor_hit.normal.y > .6:
			floor_y = to_local(floor_hit.position).y + .055
	age += dt
	for index in active_boards:
		var board := boards[index]
		var velocity := velocities[index] - Vector3.UP * GRAVITY * dt
		board.position += velocity * dt
		if board.position.y <= floor_y and velocity.y < 0:
			board.position.y = floor_y
			velocity.y = -velocity.y * .38 if bounced[index] == 0 else 0.0
			velocity.x *= .55
			bounced[index] = 1
		else:
			board.rotate_z((5.0 + index) * dt * (-1.0 if index % 2 == 0 else 1.0))
		velocities[index] = velocity
		board.scale = Vector3.ONE * (1.0 - smoothstep(.45, .61, age))
