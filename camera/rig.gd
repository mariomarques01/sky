extends Camera3D
@export var bounds := Vector2(-2, 20)
@export var vertical_dead_zone := 1.6
@export var height_lead_range := Vector2.ZERO
@export var temple_lead_in := Vector2.ZERO
@export var temple_lead_out := Vector2.ZERO
@export var cascade_preview := Vector2.ZERO

var horizontal_lead := 0.0
var vertical_reference := 0.0
const SHAKE_DURATION := .18
var shake := 0.0
var reduced_shake := false
var quality := 1
var arena_locked := false
var arena_position := Vector3.ZERO
var defeat_target: Node3D

func lock_arena(center: Vector3) -> void:
	arena_position = center + Vector3(0.0, 3.0, 12.2)
	arena_locked = true
	defeat_target = null

func focus_defeat(subject: Node3D) -> void:
	defeat_target = subject

func release_arena() -> void:
	arena_locked = false
	defeat_target = null
@onready var player := _find_player()
func _find_player() -> CharacterBody3D:
	var path: NodePath = Game.level.player
	return get_parent().get_node(path if not path.is_empty() else NodePath("Player")) as CharacterBody3D
func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	reduced_shake = bool(Save.data.get_value("video", "tremor_reduzido", false))
	quality = clampi(int(Save.data.get_value("video", "perfil", 1)), 0, 2)
	player.connect("impact", func() -> void: shake = SHAKE_DURATION)
	position = Vector3(player.position.x+1.6,2.45,10.7)
	rotation.x = -.095
	vertical_reference = player.position.y
func _process(dt: float) -> void:
	var feet := (get_parent() as Node3D).to_local(player.get_global_transform_interpolated().origin)
	var desired_lead := clampf(player.velocity.x * .22, -1.6, 1.6)
	horizontal_lead = lerpf(horizontal_lead, desired_lead, 1.0 - exp(-8.0 * dt))
	var route_lead := 0.0
	if cascade_preview.x < cascade_preview.y:
		route_lead = 1.45 * smoothstep(cascade_preview.x - 1.0, cascade_preview.x, feet.x) \
			* (1.0 - smoothstep(cascade_preview.y - 1.0, cascade_preview.y, feet.x)) \
			* smoothstep(10.2, 12.0, feet.y)
	var aim := clampf(feet.x + 1.6 + horizontal_lead + route_lead, bounds.x, bounds.y)
	var feet_y := feet.y
	if player.is_on_floor():
		vertical_reference = feet_y
	else:
		vertical_reference = clampf(vertical_reference, feet_y - vertical_dead_zone, feet_y + vertical_dead_zone)
	var vertical_lead := 0.0
	if height_lead_range.x < height_lead_range.y:
		vertical_lead = smoothstep(height_lead_range.x, height_lead_range.y, feet.x) \
			* maxf(0.0, vertical_reference - 2.6) * .17
	var temple_lead := 0.0
	if temple_lead_in.x < temple_lead_in.y and temple_lead_out.x < temple_lead_out.y:
		temple_lead = smoothstep(temple_lead_in.x, temple_lead_in.y, feet.x) \
			* (1.0 - smoothstep(temple_lead_out.x, temple_lead_out.y, feet.x)) * .55
	var target_y := 2.55 + maxf(0.0, vertical_reference) * .73 + vertical_lead + temple_lead
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	# Keep the bridge landing in frame in a tall viewport.
	var distance := 10.7 * maxf(1.0, 1.18 / aspect)
	var goal := Vector3(aim, target_y + (distance - 10.7) * .085, distance)
	if arena_locked:
		var framing := arena_position
		if is_instance_valid(defeat_target):
			framing = defeat_target.get_global_transform_interpolated().origin + Vector3(0.0, 2.0, 7.6)
		goal = (get_parent() as Node3D).to_local(framing)
		goal.z *= maxf(1.0, 1.18 / aspect)
	position.x = lerpf(position.x, goal.x, 1.0 - exp(-6.0 * dt))
	position.y = lerpf(position.y, goal.y, 1.0 - exp(-5.0 * dt))
	position.z = lerpf(position.z, goal.z, 1.0 - exp(-6.0 * dt))
	shake = maxf(0,shake-dt)
	var strength: float = [.025, .065, .11][quality]
	var elapsed := SHAKE_DURATION - shake
	v_offset = strength * (.22 if reduced_shake else 1.0) * (shake / SHAKE_DURATION) * sin(elapsed * TAU * 18.0)
