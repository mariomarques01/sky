extends Camera3D
@export var bounds := Vector2(-2, 20)
@export var vertical_dead_zone := 1.6
@export var height_lead_range := Vector2.ZERO
@export var temple_lead_in := Vector2.ZERO
@export var temple_lead_out := Vector2.ZERO
@export var cascade_preview := Vector2.ZERO

@export_group("Seguimento")
@export var framing_offset := Vector3(1.6, 2.55, 10.7)
@export var follow_response := Vector3(6.0, 5.0, 6.0)
@export var lead_per_speed := .22
@export var max_horizontal_lead := 1.6
@export var horizontal_lead_response := 8.0
@export var elevation_weight := .73
@export var min_view_aspect := 1.18
@export var portrait_height_compensation := .085

@export_group("Trechos")
@export var cascade_horizontal_lead := 1.45
@export var cascade_blend_distance := 1.0
@export var cascade_height_range := Vector2(10.2, 12.0)
@export var height_lead_threshold := 2.6
@export var height_lead_weight := .17
@export var temple_vertical_lead := .55

@export_group("Inclinação")
@export var rest_pitch_degrees := -5.443
@export var crouch_look_degrees := 2.4
@export var fast_fall_look_degrees := 3.2
@export var fast_fall_speed_range := Vector2(8.0, 16.0)
@export var pitch_response := 5.0

@export_group("Arena e tremor")
@export var arena_offset := Vector3(0.0, 3.0, 12.2)
@export var defeat_offset := Vector3(0.0, 2.0, 7.6)
@export_range(.01, 1.0, .01) var shake_duration := .18
@export var shake_frequency := 18.0
@export var shake_strengths := Vector3(.025, .065, .11)
@export_range(0.0, 1.0) var reduced_shake_multiplier := .22

var horizontal_lead := 0.0
var vertical_reference := 0.0
var shake := 0.0
var snap_pending := false
var reduced_shake := false
var quality := 1
var arena_locked := false
var arena_position := Vector3.ZERO
var defeat_target: Node3D

func lock_arena(center: Vector3) -> void:
	arena_position = center + arena_offset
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
	player.connect("impact", func() -> void: shake = shake_duration)
	player.get_node("State").entered.connect(_on_player_state)
	position = Vector3(player.position.x + framing_offset.x, framing_offset.y, framing_offset.z)
	rotation.x = deg_to_rad(rest_pitch_degrees)
	vertical_reference = player.position.y
func _on_player_state(state: StringName) -> void:
	# Cut straight to the checkpoint instead of panning back over the whole level.
	if state == &"Respawn":
		snap_pending = true

func _process(dt: float) -> void:
	var feet := (get_parent() as Node3D).to_local(player.get_global_transform_interpolated().origin)
	var desired_lead := clampf(player.velocity.x * lead_per_speed, -max_horizontal_lead, max_horizontal_lead)
	horizontal_lead = lerpf(horizontal_lead, desired_lead, 1.0 - exp(-horizontal_lead_response * dt))
	var route_lead := 0.0
	if cascade_preview.x < cascade_preview.y:
		route_lead = cascade_horizontal_lead * smoothstep(cascade_preview.x - cascade_blend_distance, cascade_preview.x, feet.x) \
			* (1.0 - smoothstep(cascade_preview.y - cascade_blend_distance, cascade_preview.y, feet.x)) \
			* smoothstep(cascade_height_range.x, cascade_height_range.y, feet.y)
	var aim := clampf(feet.x + framing_offset.x + horizontal_lead + route_lead, bounds.x, bounds.y)
	var feet_y := feet.y
	if player.is_on_floor():
		vertical_reference = feet_y
	else:
		vertical_reference = clampf(vertical_reference, feet_y - vertical_dead_zone, feet_y + vertical_dead_zone)
	var vertical_lead := 0.0
	if height_lead_range.x < height_lead_range.y:
		vertical_lead = smoothstep(height_lead_range.x, height_lead_range.y, feet.x) \
			* maxf(0.0, vertical_reference - height_lead_threshold) * height_lead_weight
	var temple_lead := 0.0
	if temple_lead_in.x < temple_lead_in.y and temple_lead_out.x < temple_lead_out.y:
		temple_lead = smoothstep(temple_lead_in.x, temple_lead_in.y, feet.x) \
			* (1.0 - smoothstep(temple_lead_out.x, temple_lead_out.y, feet.x)) * temple_vertical_lead
	var target_y := framing_offset.y + maxf(0.0, vertical_reference) * elevation_weight + vertical_lead + temple_lead
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / maxf(view.y, 1.0)
	# Keep the bridge landing in frame in a tall viewport.
	var distance := framing_offset.z * maxf(1.0, min_view_aspect / aspect)
	var goal := Vector3(aim, target_y + (distance - framing_offset.z) * portrait_height_compensation, distance)
	if arena_locked:
		var framing := arena_position
		if is_instance_valid(defeat_target):
			framing = defeat_target.get_global_transform_interpolated().origin + defeat_offset
		goal = (get_parent() as Node3D).to_local(framing)
		goal.z *= maxf(1.0, min_view_aspect / aspect)
		if not is_instance_valid(defeat_target):
			# Follow a player who backs out of the arena or jumps above the frame.
			var half_height := goal.z * tan(deg_to_rad(fov * .5))
			var half_width := maxf(half_height * aspect - 1.4, .5)
			goal.x = clampf(goal.x, feet.x - half_width, feet.x + half_width)
			goal.y = maxf(goal.y, feet.y + 2.6 - half_height)
	if snap_pending:
		snap_pending = false
		if position.distance_to(goal) > 1.5:
			position = goal
	position.x = lerpf(position.x, goal.x, 1.0 - exp(-follow_response.x * dt))
	if arena_locked and not is_instance_valid(defeat_target):
		# A long jump out of the arena is faster than the smoothing.
		var edge := position.z * tan(deg_to_rad(fov * .5)) * aspect - .7
		if edge > 1.0:
			position.x = clampf(position.x, feet.x - edge, feet.x + edge)
	position.y = lerpf(position.y, goal.y, 1.0 - exp(-follow_response.y * dt))
	position.z = lerpf(position.z, goal.z, 1.0 - exp(-follow_response.z * dt))
	var pitch := rest_pitch_degrees
	if player.is_on_floor():
		if player.crouched and not player.is_rolling() and not player.sliding:
			pitch -= crouch_look_degrees
	else:
		pitch -= fast_fall_look_degrees * smoothstep(fast_fall_speed_range.x, fast_fall_speed_range.y, -player.velocity.y)
	rotation.x = deg_to_rad(rest_pitch_degrees) if arena_locked else lerpf(
		rotation.x, deg_to_rad(pitch), 1.0 - exp(-pitch_response * dt))
	shake = maxf(0,shake-dt)
	var strength := shake_strengths[quality]
	var elapsed := shake_duration - shake
	v_offset = strength * (reduced_shake_multiplier if reduced_shake else 1.0) * (shake / shake_duration) * sin(elapsed * TAU * shake_frequency)
