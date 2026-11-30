extends Node3D

const ROLL_SPIN_RATE := 25.2
const ActionClips = preload("res://player/animations/action_clips.gd")
const BLEND_TIME := .14
const LEDGE_BLEND_TIME := .14
const LEDGE_CLIMB_DURATION := .26
const POWER_CELEBRATION_DURATION := 2.0
const PowerAura = preload("res://environment/effects/PowerAura.tscn")
const LEG_BONES := [["LeftUpLeg", "LeftLeg", "LeftFoot"], ["RightUpLeg", "RightLeg", "RightFoot"]]

@export_range(0.0, 0.4, 0.01) var stretch_intensity := 0.14
@export_range(0.0, 0.4, 0.01) var landing_squash := 0.22

@onready var explorer: Node3D = $Explorer
@onready var rig := explorer.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
@onready var library := explorer.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
@onready var tree: AnimationTree = $AnimationTree
@onready var machine := tree.tree_root as AnimationNodeStateMachine
@onready var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
@onready var explorer_meshes := explorer.find_children("*", "MeshInstance3D", true, false)
var rest: Array[Transform3D] = []
var blend_from: Array[Transform3D] = []
var spin_from := Quaternion.IDENTITY
var spin_pivot := .72
var roll_exit := false
var landing_force := 0.0
var pose_name: StringName
var authored_pose := false
var quality := 1
var takeoff_time := 0.0
var takeoff_origin_y := 0.0
var pose_time := 0.0
var gait := 0.0
var low_gait := 0.0
var step_offset := 0.0
var ledge_offset := Vector3.ZERO
var ledge_blend_time := 0.0
var climb_offset := Vector3.ZERO
var climb_time := LEDGE_CLIMB_DURATION
var power_aura: MeshInstance3D
var celebrating_power: StringName
var celebration_time := POWER_CELEBRATION_DURATION

func _ready() -> void:
	power_aura = PowerAura.instantiate() as MeshInstance3D
	power_aura.position = Vector3(0, .76, -.48)
	power_aura.hide()
	get_parent().add_child.call_deferred(power_aura)
	rig.reset_bone_poses()
	for index in rig.get_bone_count():
		rest.append(rig.get_bone_global_rest(index))
	var animation_root := library.get_node(library.root_node)
	library.add_animation_library(&"actions", ActionClips.library_for(self, rig, animation_root.get_path_to(rig)))
	tree.anim_player = tree.get_path_to(library)
	tree.root_node = tree.get_path_to(animation_root)
	library.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Resolve imported clips on a private copy of the tree for this player.
	machine = machine.duplicate(true) as AnimationNodeStateMachine
	tree.tree_root = machine
	playback = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	for state in machine.get_node_list():
		var node := machine.get_node(state) as AnimationNodeAnimation
		if node and ActionClips.POSES.has(state):
			node.animation = StringName("actions/" + str(state))
		elif node and node.animation == &"Walking" and library.has_animation(state):
			node.animation = state

func set_quality(value: int) -> void:
	quality = value
	for mesh: MeshInstance3D in explorer_meshes:
		mesh.lod_bias = [0.45, 0.8, 1.0][quality]

func register_landing(speed: float) -> void:
	landing_force = clampf(inverse_lerp(2.0, 12.0, speed), .18, 1.0)

func anticipate_jump() -> void:
	takeoff_origin_y = (get_parent() as Node3D).global_position.y
	takeoff_time = .065

func soften_step(rise: float) -> void:
	step_offset -= rise
	position.y = step_offset

func soften_ledge_snap(offset: Vector3) -> void:
	climb_time = LEDGE_CLIMB_DURATION
	ledge_offset = offset
	ledge_blend_time = LEDGE_BLEND_TIME

func start_ledge_climb(offset: Vector3) -> void:
	ledge_blend_time = 0.0
	step_offset = 0.0
	climb_offset = offset
	climb_time = 0.0

func celebrate_power(power: StringName) -> void:
	celebrating_power = power
	celebration_time = 0.0
	power_aura.show()

func animate_power_celebration(dt: float) -> void:
	if celebrating_power == &"":
		return
	celebration_time = minf(celebration_time + dt, POWER_CELEBRATION_DURATION)
	var rise := smoothstep(0.0, .38, celebration_time)
	var release := 1.0 - smoothstep(1.1, POWER_CELEBRATION_DURATION, celebration_time)
	var weight := rise * release
	var aura_color: Color = Powers.COLORS[celebrating_power]
	aura_color.a = weight
	var material := power_aura.get_active_material(0) as StandardMaterial3D
	material.albedo_color = aura_color
	power_aura.scale = Vector3.ONE * (1.25 + .55 * rise + .08 * sin(celebration_time * 10.0))
	match celebrating_power:
		&"orelhas":
			pitch("LeftArm", -76.0 * weight)
			pitch("RightArm", -76.0 * weight)
			pitch("Spine", 16.0 * weight)
		&"salto_dourado":
			pitch("RightArm", -138.0 * weight)
			pitch("RightForeArm", -28.0 * weight)
			pitch("Head", -12.0 * weight)
		&"ima_cristal":
			pitch("LeftArm", -55.0 * weight)
			pitch("RightArm", -55.0 * weight)
			pitch("LeftForeArm", -72.0 * weight)
			pitch("RightForeArm", -72.0 * weight)
			pitch("Head", 10.0 * weight)
		&"escavar":
			pitch("RightArm", -94.0 * weight)
			pitch("RightForeArm", -48.0 * weight)
			pitch("Spine", 20.0 * weight)
	if celebration_time >= POWER_CELEBRATION_DURATION:
		celebrating_power = &""
		power_aura.hide()

func update_pose(next: StringName, facing: float, speed: float, dt: float, shield: float, vertical_speed := 0.0, landing := 0.0, strike_index := -1, strike_time := 0.0) -> void:
	if next in [&"Death", &"Hurt"]:
		climb_time = LEDGE_CLIMB_DURATION
	var climb_displacement := Vector3.ZERO
	if climb_time < LEDGE_CLIMB_DURATION:
		next = &"LedgeClimb"
		var rise := 1.0 - smoothstep(0.0, .18, climb_time)
		var pull := 1.0 - smoothstep(.09, LEDGE_CLIMB_DURATION, climb_time)
		climb_displacement = climb_offset * Vector3(pull, rise, pull)
		climb_time = minf(climb_time + dt, LEDGE_CLIMB_DURATION)
	var deformation: float = [.60, .85, 1.0][quality]
	var height := 1.0 + deformation * stretch_intensity * clampf(absf(vertical_speed) / 11.0, 0.0, 1.0)
	height -= deformation * landing_squash * landing_force * smoothstep(0.0, .08, landing)
	if next in [&"Punch", &"Kick", &"AirKick", &"Roll", &"Dive", &"BellySlide"]:
		height = 1.0
	var takeoff_offset := 0.0
	if vertical_speed > 0.0 and takeoff_time > 0.0 and next not in [&"Hurt", &"Death"]:
		var anticipation := smoothstep(0.0, .065, takeoff_time)
		height -= [.10, .16, .20][quality] * anticipation
		var risen := (get_parent() as Node3D).global_position.y - takeoff_origin_y
		takeoff_offset = -maxf(0.0, risen) * anticipation
	takeoff_time = maxf(0.0, takeoff_time - dt)
	var width := 1.0 / sqrt(height)
	scale = Vector3(width, height, width)
	var pose_changed := next != pose_name
	if pose_changed:
		roll_exit = pose_name == &"Roll"
		blend_from.clear()
		for index in rig.get_bone_count():
			blend_from.append(rig.get_bone_pose(index))
		spin_from = explorer.quaternion
		pose_name = next
		pose_time = 0
	pose_time += dt
	if next == &"DoubleJump":
		var impulse := 1.0 - smoothstep(.015, .145, pose_time)
		scale *= Vector3(1.0 - .09 * impulse * deformation, 1.0 + .20 * impulse * deformation, 1.0 - .09 * impulse * deformation)
	elif next == &"Roll":
		var tuck_in := 1.0 - smoothstep(0.0, .11, pose_time)
		scale *= Vector3(1.0 + .12 * tuck_in * deformation, 1.0 - .19 * tuck_in * deformation, 1.0 + .10 * tuck_in * deformation)
	rotation.y = lerp_angle(rotation.y, facing * PI / 2.0, 1.0 - exp(-18.0 * dt))
	step_offset = move_toward(step_offset, 0.0, 2.8 * dt)
	position = Vector3.UP * (step_offset + takeoff_offset) + climb_displacement
	position += ledge_offset * smoothstep(0.0, LEDGE_BLEND_TIME, ledge_blend_time)
	ledge_blend_time = maxf(0.0, ledge_blend_time - dt)

	var state := &"Land" if next == &"Landing" else next
	authored_pose = false
	if machine.has_node(state):
		var node := machine.get_node(state) as AnimationNodeAnimation
		authored_pose = node.animation != &"Walking" and library.has_animation(node.animation)
	tree.active = authored_pose
	if authored_pose:
		if pose_changed or playback.get_current_node() != state:
			rig.reset_bone_poses()
			playback.start(state)
		tree.advance(dt)
	elif next in [&"Walk", &"Run"]:
		var clip := &"Running" if next == &"Run" else &"Walking"
		var stride := 2.6 if next == &"Run" else 1.65
		gait = fposmod(gait + speed * dt / stride, 1.0)
		if library.current_animation != clip:
			library.play(clip)
		library.seek(gait * library.get_animation(clip).length, true)
		# Keep the stride, with a tighter arm swing around the cuffs and belt.
		for side in ["Left", "Right"]:
			for label in ["Arm", "ForeArm", "Hand"]:
				var index := joint(side + label)
				var neutral := rig.get_bone_rest(index).basis.get_rotation_quaternion()
				var animated := rig.get_bone_pose_rotation(index)
				rig.set_bone_pose_rotation(index, neutral.slerp(animated, .63))
	else:
		rig.reset_bone_poses()
		if next in [&"Punch", &"Kick", &"AirKick"]:
			pose_strike(next, strike_index, pose_time if next == &"AirKick" else strike_time)
		else:
			pose_action(next, speed, dt, vertical_speed)

	if next == &"Run":
		pitch("Spine", 12.0 * clampf(speed / 7.0, 0.0, 1.0))

	var blend_duration := BLEND_TIME
	if next in [&"Jump", &"Landing", &"Hurt"] and not roll_exit:
		blend_duration = .035
	elif next in [&"Punch", &"Kick", &"AirKick"]:
		blend_duration = .05
	var weight := smoothstep(0.0, blend_duration, pose_time)
	if weight < 1.0:
		for index in rig.get_bone_count():
			rig.set_bone_pose(index, blend_from[index].interpolate_with(rig.get_bone_pose(index), weight))

	if next == &"Death":
		celebrating_power = &""
		power_aura.hide()
	animate_power_celebration(dt)

	var spin := Vector3.ZERO
	match next:
		&"Roll":
			spin.x = fposmod(pose_time * ROLL_SPIN_RATE, TAU)
		&"TripleJump", &"SideFlip", &"Rollout":
			spin.x = TAU * smoothstep(0.0, .54, pose_time)
		&"Backflip":
			spin.x = -TAU * smoothstep(0.0, .6, pose_time)
		&"PoundWindup":
			spin.x = TAU * smoothstep(0.0, .5, pose_time)
	explorer.quaternion = spin_from.slerp(Quaternion.from_euler(spin), weight)
	spin_pivot = lerpf(spin_pivot, .43 if next == &"Roll" else .72, 1.0 - exp(-25.0 * dt))
	var pivot := Vector3.UP * spin_pivot
	explorer.position = pivot - explorer.basis * pivot
	visible = shield <= 0 or fmod(shield, .14) < .1

func death_arc(progress: float) -> void:
	position.y = 4.6 * progress * (1.0 - progress) - 1.05 * pow(progress, 2.0)
	var shrink := lerpf(1.0, .56, smoothstep(.48, 1.0, progress))
	scale = Vector3(shrink, shrink, shrink)
	explorer.rotation.x = TAU * smoothstep(0.0, 1.0, progress)
	var pivot := Vector3.UP * 0.72
	explorer.position = pivot - explorer.basis * pivot

func reset_after_death() -> void:
	spin_pivot = .72
	step_offset = 0.0
	position.y = 0.0
	explorer.rotation = Vector3.ZERO
	explorer.position = Vector3.ZERO

func joint(label: String) -> int:
	return rig.find_bone("mixamorig_" + label)

func pitch(label: String, degrees: float) -> void:
	var index := joint(label)
	var pose := rig.get_bone_global_pose(index)
	pose.basis = Basis(Vector3.RIGHT, deg_to_rad(degrees)) * pose.basis
	rig.set_bone_global_pose(index, pose)

func aim_bone(index: int, child: int, destination: Vector3) -> void:
	var pose := rig.get_bone_global_pose(index)
	var current := rig.get_bone_global_pose(child).origin - pose.origin
	var target := destination - pose.origin
	pose.basis = Basis(Quaternion(current.normalized(), target.normalized())) * pose.basis
	rig.set_bone_global_pose(index, pose)

func plant_leg(side: int, offset: Vector3, foot_pitch: float) -> void:
	var upper := joint(LEG_BONES[side][0])
	var knee := joint(LEG_BONES[side][1])
	var foot := joint(LEG_BONES[side][2])
	var hip := rig.get_bone_global_pose(upper).origin
	var thigh := rest[upper].origin.distance_to(rest[knee].origin)
	var shin := rest[knee].origin.distance_to(rest[foot].origin)
	var toward := rest[foot].origin + offset - hip
	var distance := clampf(toward.length(), absf(thigh - shin) + .001, thigh + shin - .001)
	var axis := toward.normalized()
	var forward := (Vector3.BACK - axis * axis.z).normalized()
	var along := (thigh * thigh - shin * shin + distance * distance) / (2.0 * distance)
	var knee_target := hip + axis * along + forward * sqrt(maxf(0.0, thigh * thigh - along * along))
	aim_bone(upper, knee, knee_target)
	aim_bone(knee, foot, hip + axis * distance)
	var ankle := rig.get_bone_global_pose(foot)
	ankle.basis = Basis(Vector3.RIGHT, deg_to_rad(foot_pitch)) * rest[foot].basis
	rig.set_bone_global_pose(foot, ankle)

# Rotate around the character's lateral axis in the parent's frame. Only
# the joint rotation changes, so bind offsets and limb lengths stay intact.
func rotate_strike_joint(label: String, degrees: float) -> void:
	var index := joint(label)
	var parent := rig.get_bone_parent(index)
	var parent_rotation := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var axis := parent_rotation.inverse() * Vector3.RIGHT
	var rotation_delta := Quaternion(axis.normalized(), deg_to_rad(degrees))
	rig.set_bone_pose_rotation(index, rotation_delta * rig.get_bone_pose_rotation(index))

func pose_strike(next: StringName, stage: int, elapsed: float) -> void:
	if next == &"Punch":
		var side := "Right" if stage == 1 else "Left"
		var peak := .09 if stage == 1 else .12
		var reach := smoothstep(0, peak, elapsed) * (1.0 - smoothstep(peak, .30, elapsed))
		rotate_strike_joint(side + "Arm", -65.0 * reach)
		rotate_strike_joint(side + "ForeArm", -15.0 * reach)
		return
	var lift := smoothstep(0, .09, elapsed) * (1.0 - smoothstep(.18, .38, elapsed))
	var extend := smoothstep(.06, .14, elapsed) * (1.0 - smoothstep(.20, .34, elapsed))
	rotate_strike_joint("RightUpLeg", -54.0 * lift)
	rotate_strike_joint("RightLeg", 38.0 * (lift - extend))

func pose_action(next: StringName, speed: float, dt: float, vertical_speed: float) -> void:
	var sink := .008 * sin(3.8 * pose_time)
	var lean := sink * 100.0
	var arms := Vector2.ZERO
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var toe_angle := 0.0
	match next:
		&"Idle":
			var breath := sin(TAU * pose_time / 3.2)
			sink = .006 * breath
			lean = .5 * breath
			pitch("Spine2", -.9 * breath)
		&"Crouch":
			sink = .26
			lean = 31.0
			arms = Vector2(-28.0, -28.0)
			low_gait = fposmod(low_gait + minf(speed / .57, 5.5) * dt, 1.0)
			for side in 2:
				var phase := fposmod(low_gait + side * .5, 1.0)
				if phase < .6:
					feet[side].z = lerpf(.16, -.16, phase / .6)
				else:
					var swing := (phase - .6) / .4
					feet[side].z = lerpf(-.16, .16, smoothstep(0.0, 1.0, swing))
					feet[side].y = sin(PI * swing) * .07
				feet[side] *= smoothstep(.03, .65, speed)
		&"Slide", &"SlopeSlide", &"Skid":
			sink = .24
			lean = -8.0 - 26.0 * clampf(speed / 9.0, 0.0, 1.0)
			arms = Vector2(-36.0, -43.0)
			feet[0].z = .23
			feet[1].z = .09
		&"Dive", &"BellySlide":
			sink = .26 if next == &"BellySlide" else .10
			lean = 28.0
			arms = Vector2(-65.0, -65.0)
			feet[0] = Vector3(0, .18, -.22)
			feet[1] = Vector3(0, .14, -.16)
		&"Landing", &"Hurt", &"Bonk":
			sink = .14 * (1.0 - smoothstep(.02, .22, pose_time))
			lean = 24.0 if next == &"Landing" else -21.0
			arms = Vector2(-32.0, 16.0)
		&"Jump", &"GoldenJump", &"ChainJump", &"TripleJump", &"Backflip", &"SideFlip", &"Bounce", &"WallKick", &"PoleJump", &"Fall", &"Rollout":
			var tuck := smoothstep(-8.0, 4.0, vertical_speed)
			lean = lerpf(-8.0, 18.0, tuck)
			arms = Vector2(-18.0 - 29.0 * tuck, 12.0 - 30.0 * tuck)
			feet[0] = Vector3(0, .055 + .19 * tuck, .035 + .14 * tuck)
			feet[1] = Vector3(0, .025 + .12 * tuck, -.085)
			toe_angle = 13.0 * tuck
		&"DoubleJump":
			var tuck := 1.0 - smoothstep(.045, .22, pose_time)
			sink = .13 * tuck
			lean = lerpf(-5.0, 24.0, tuck)
			arms = Vector2(-115.0, -98.0).lerp(Vector2(-32.0, 14.0), 1.0 - tuck)
			feet[0] = Vector3(0, .30, .24) * tuck
			feet[1] = Vector3(0, .22, .13) * tuck
		&"Glide":
			lean = 31.0
			arms = Vector2(-49.0, -49.0)
			feet[0] = Vector3(0, .11, -.19)
			feet[1] = feet[0]
		&"LongJump":
			lean = 25.0
			arms = Vector2(-73.0, -19.0)
			feet[0] = Vector3(0, .23, .31)
			feet[1] = Vector3(0, .12, -.18)
		&"PoundWindup", &"GroundPound":
			var tuck := 1.0 if next == &"PoundWindup" else .4
			lean = 30.0 * tuck
			arms = Vector2(-61.0, -61.0)
			feet[0] = Vector3(0, .42, .19) * tuck
			feet[1] = feet[0]
		&"LedgeClimb":
			var pull := smoothstep(0.0, .16, pose_time)
			lean = 29.0 * sin(PI * pull)
			arms = Vector2(-140.0, -140.0).lerp(Vector2(-22.0, -22.0), pull)
			feet[0] = Vector3(0, .25, .13) * sin(PI * pull)
			feet[1] = feet[0]
		&"LedgeHang", &"WallSlide", &"Climb":
			var climb := sin(pose_time * 11.0) if next == &"Climb" else 0.0
			arms = Vector2(-140.0 + 24.0 * climb, -140.0 - 24.0 * climb)
			feet[0] = Vector3(0, .15 + .10 * climb, .11)
			feet[1] = Vector3(0, .15 - .10 * climb, .11)
		&"Roll":
			sink = .30
			lean = 39.0
			arms = Vector2(-62.0, -62.0)
			feet[0] = Vector3(0, .15, .28)
			feet[1] = feet[0]
	var hips := joint("Hips")
	rig.set_bone_pose_position(hips, rig.get_bone_pose_position(hips) - Vector3.UP * sink)
	pitch("Spine", lean)
	pitch("Head", -lean * .43)
	pitch("LeftArm", arms.x)
	pitch("RightArm", arms.y)
	if next == &"Crouch":
		pitch("LeftForeArm", -29.0)
		pitch("RightForeArm", -29.0)
	for side in 2:
		plant_leg(side, feet[side], toe_angle)
