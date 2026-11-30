extends CharacterBody3D
signal impact
signal ground_pound(point: Vector3)

const Grounded = preload("res://player/states/grounded.gd")
const Airborne = preload("res://player/states/airborne.gd")
const Traversal = preload("res://player/states/traversal.gd")

const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const ImpactRing = preload("res://environment/effects/ImpactRing.tscn")
var impact_ring: Node3D
var roll_burst: Node3D

const GroundDust = preload("res://environment/effects/GroundDust.tscn")
const GLIDE_DURATION := 2.5
var glide_time := GLIDE_DURATION
var gliding := false
@onready var magnet := $CrystalMagnet as Area3D

const WIND_FEATHER_DURATION := 6.0
var wind_feather_time := 0.0

const IMPACT_STOP_SECONDS := 0.05
const ROLL_BUFFER_WINDOW := .15
const RollSound = preload("res://audio/sfx/roll.wav")
const GROUND_DUST_POOL_SIZE := 8
@export var run_speed := 4.55
@export var crouch_speed := 2.2
@export var crouch_height := 0.92
@export var slide_speed := 7.5
@export var slide_braking := 19.0
@export var acceleration := 13.5
@export var braking := 28.0
@export var air_control := .7
@export var jump_speed := 8.6
@export var double_jump_multiplier := 1.22
@export var gravity := 23.0
@export var grace := .13
@export var buffer_window := .14
var facing := 1.0
var coyote := 0.0
var buffered := 0.0
var jump_during_hit_stop := false
var jumps := 0
@export_range(1.5, 2.5, .05) var roll_duration := 1.8
@export var roll_speed := 5.6
@export var roll_recharge := .35
var roll_remaining := 0.0
var roll_cooldown := 0.0
@onready var roll_streaks: CPUParticles3D = $RollStreaks
@onready var roll_audio: AudioStreamPlayer = $RollAudio
var stun := 0.0
var recovery := 0.0
var landing := 0.0
var slide_dust_timer := 0.0
var step_distance := 0.0
var stomp_chain := 0
var quality := 1
var buffered_roll_time := 0.0
var crouched := false
var sliding := false
const CHAIN_WINDOW := .25
const WALL_WINDOW := .233
const POUND_WINDUP := .5

var air_move: StringName = &""
var chain_stage := 0
var chain_time := 0.0
var ground_jump_stage := 0
var wall_time := 0.0
var wall_direction := 0.0
var last_kick_wall: RID
var skid_direction := 0.0
var pound_time := 0.0
var dive_used := false
var belly_slide := false
const STRIKE_DURATIONS := [.467, .533, .867]
const STRIKE_ACTIVE_FROM := [.067, .033, 0.0]
const STRIKE_ACTIVE_TO := [.167, .133, .267]
var strike_index := -1
var strike_time := 0.0
var combo_buffered := false
var slope_slide := false
var cannon: Node3D
var pole_height := 0.0
var pole: Node3D
var pole_cooldown := 0.0
var ledge: Node3D
var ledge_local_top := Vector3.ZERO
var ledge_local_hang := Vector3.ZERO
var ledge_elapsed := 0.0
var ledge_cooldown := 0.0
var standing_capsule: CapsuleShape3D
var capsule_query := PhysicsShapeQueryParameters3D.new()
var step_contact := KinematicCollision3D.new()
var climb_poles: Array[Node3D] = []
var wind_zones: Array[Area3D] = []
var ground_dust_pool: Array[CPUParticles3D] = []
@onready var visual := $Visual as Node3D
@onready var collision: CollisionShape3D = $Collision
@onready var capsule := collision.shape as CapsuleShape3D
@onready var states := $State as Node
@onready var health := $Health as Node
func _enter_tree() -> void:
	var tree := get_tree()
	tree.node_added.connect(track_movement_node)
	tree.node_removed.connect(untrack_movement_node)
	for candidate in tree.get_nodes_in_group(&"climb_pole"):
		track_movement_node(candidate)
	for candidate in tree.get_nodes_in_group(&"movement_wind"):
		track_movement_node(candidate)

func _exit_tree() -> void:
	var tree := get_tree()
	tree.node_added.disconnect(track_movement_node)
	tree.node_removed.disconnect(untrack_movement_node)
	climb_poles.clear()
	wind_zones.clear()

func track_movement_node(node: Node) -> void:
	if node is Node3D and node.is_in_group(&"climb_pole") and not climb_poles.has(node):
		climb_poles.append(node)
	if node is Area3D and node.is_in_group(&"movement_wind") and not wind_zones.has(node):
		wind_zones.append(node)

func untrack_movement_node(node: Node) -> void:
	if node is Node3D:
		climb_poles.erase(node)
	if node is Area3D:
		wind_zones.erase(node)

func set_quality(value: int) -> void:
	quality = clampi(value, 0, 2)
	visual.set_quality(quality)

func _ready() -> void:
	roll_audio.stream = Audio.prepare_music_loop(RollSound)
	if OS.has_feature("web"):
		roll_audio.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	set_quality(int(Save.data.get_value("video", "perfil", 1)))
	impact_ring = ImpactRing.instantiate() as Node3D
	impact_ring.top_level = true
	add_child(impact_ring)
	impact_ring.ring.show()
	RenderWarmup.stage(impact_ring, ImpactRing)
	impact_ring.ring.hide()
	roll_burst = ImpactRing.instantiate() as Node3D
	roll_burst.top_level = true
	add_child(roll_burst)
	standing_capsule = capsule.duplicate() as CapsuleShape3D
	magnet.monitoring = Powers.has(&"ima_cristal")
	Powers.granted.connect(enable_magnet)
	Powers.reset.connect(reset_powers)
	capsule_query.shape = standing_capsule
	capsule_query.exclude = [get_rid()]
	for _index in GROUND_DUST_POOL_SIZE:
		var dust := GroundDust.instantiate() as CPUParticles3D
		dust.top_level = true
		add_child(dust)
		ground_dust_pool.append(dust)
	RenderWarmup.stage(ground_dust_pool[0], GroundDust)
	RenderWarmup.stage(roll_streaks, roll_streaks.mesh)

func capsule_fits(feet: Vector3) -> bool:
	capsule_query.transform = Transform3D(global_basis, feet + Vector3.UP * (standing_capsule.height * .5 + .015))
	capsule_query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(capsule_query, 1).is_empty()

func surface_between(start: Vector3, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func try_grab_pole() -> void:
	Traversal.try_grab_pole(self)

func update_pole(axis: float, dt: float, jump_pressed := false) -> void:
	Traversal.update_pole(self, axis, dt, jump_pressed or Input.is_action_just_pressed("jump"))

func wind_at_player() -> float:
	var gust := 0.0
	for zone in wind_zones:
		if zone.overlaps_body(self):
			gust += float(zone.get_meta("horizontal_speed", 2.0))
	return gust

func enter_cannon(barrel: Node3D) -> void:
	if recovery > 0 or stun > 0 or is_instance_valid(cannon):
		return
	reset_moves()
	cannon = barrel
	velocity = Vector3.ZERO
	sliding = false
	buffered = 0
	global_position = cannon.global_position
	reset_physics_interpolation()
	states.enter(&"Cannon")

func reset_moves() -> void:
	jump_during_hit_stop = false
	buffered_roll_time = 0.0
	stop_roll()
	cannon = null
	strike_index = -1
	combo_buffered = false
	pole = null
	pole_cooldown = 0
	ledge = null
	ledge_cooldown = 0
	slope_slide = false
	air_move = &""
	chain_stage = 0
	chain_time = 0
	ground_jump_stage = 0
	wall_time = 0
	last_kick_wall = RID()
	skid_direction = 0
	pound_time = 0
	dive_used = false
	belly_slide = false

func strike_is_active() -> bool:
	return strike_index >= 0 and strike_time >= STRIKE_ACTIVE_FROM[strike_index] and strike_time <= STRIKE_ACTIVE_TO[strike_index]

func is_striking() -> bool:
	return strike_is_active() or sliding or belly_slide or slope_slide or air_move in [&"Dive", &"AirKick", &"GroundPound"]

func hurt(source_x: float) -> void:
	if recovery == 0 and not Game.is_hit_stopped() and health.hit():
		stomp_chain = 0
		impact.emit()
		Audio.vibrate(45)
		if Game.health <= 0:
			die()
		else:
			reset_moves()
			stun = .23
			sliding = false
			var away := signf(global_position.x - source_x)
			velocity = Vector3(4 * (away if away != 0 else -facing), 4, 0)
func die() -> void:
	stomp_chain = 0
	glide_time = GLIDE_DURATION
	gliding = false
	wind_feather_time = 0.0
	reset_moves()
	states.enter(&"Death")
	recovery = .35
	sliding = false
	coyote = 0
	buffered = 0
	landing = 0
	velocity = Vector3.ZERO
func bounce(launch_speed := 0.0) -> void:
	reset_moves()
	sliding = false
	coyote = 0
	velocity.y = launch_speed if launch_speed > 0 else jump_speed * .82
	air_move = &"Bounce"
	jumps = 1
func stomp_enemy(held: bool) -> int:
	stomp_chain = mini(stomp_chain + 1, 5)
	bounce(jump_speed * 1.12 if held else 0.0)
	Game.hit_stop(IMPACT_STOP_SECONDS)
	impact.emit()
	Audio.play(&"stomp")
	Audio.vibrate(28)
	return stomp_chain

func jump_capacity() -> int:
	return 3 if Powers.has(&"salto_dourado") else 2

func update_horizontal(axis: float, dt: float, grounded: bool) -> void:
	if air_move in [&"GroundPound", &"PoundWindup"]:
		velocity.x = 0
	elif not grounded and air_move == &"Dive":
		return
	elif grounded and slope_slide and coyote > 0:
		var downslope := get_floor_normal().x
		velocity.x = clampf((velocity.x + downslope * 40.0 * dt) * exp(-2.5 * dt), -10, 10)
	elif grounded and (sliding or belly_slide):
		var friction := 5.5 if belly_slide else slide_braking
		velocity.x = move_toward(velocity.x, 0, friction * dt)
		if absf(velocity.x) <= crouch_speed:
			sliding = false
			belly_slide = false
	elif grounded and skid_direction != 0:
		velocity.x = move_toward(velocity.x, 0, braking * dt)
		if is_zero_approx(velocity.x):
			skid_direction = 0
			velocity.x = axis * 1.65
	else:
		var rate := acceleration
		if is_zero_approx(axis):
			rate = braking
		elif grounded and absf(axis) < .99:
			rate *= lerpf(1.0, .55, clampf(absf(velocity.x) / run_speed, 0.0, 1.0))
		if not grounded and air_move == &"LongJump":
			rate = 3.4
		velocity.x = move_toward(velocity.x, axis * (crouch_speed if crouched else run_speed),
			rate * dt * (1.0 if grounded else air_control))

func emit_ground_dust(direction: Vector3, particles: int) -> void:
	for dust in ground_dust_pool:
		if dust.visible:
			continue
		dust.global_position = global_position + Vector3(0.0, 0.09, 0.25)
		dust.direction = direction
		dust.amount = maxi(1, roundi(particles * [.45, .75, 1.0][quality]))
		dust.show()
		dust.restart()
		return

func update_magnet(dt: float) -> void:
	if not magnet.monitoring:
		return
	var target := global_position + Vector3.UP * .52
	for pickup in magnet.get_overlapping_areas():
		if not pickup.has_method("can_be_attracted") or not pickup.can_be_attracted():
			continue
		var point: Vector3 = pickup.global_position
		if point.distance_squared_to(target) <= 9.0 and surface_between(point, target).is_empty():
			pickup.global_position = point.move_toward(target, 5.5 * dt)

func reset_powers() -> void:
	magnet.set_deferred("monitoring", false)

func enable_magnet(power: StringName) -> void:
	if power == &"ima_cristal":
		magnet.set_deferred("monitoring", true)

func is_rolling() -> bool:
	return roll_remaining > 0.0

func start_roll() -> void:
	roll_remaining = roll_duration
	slope_slide = false
	strike_index = -1
	combo_buffered = false
	sliding = false
	skid_direction = 0.0
	wall_time = 0.0
	chain_time = 0.0
	ground_jump_stage = 0
	Grounded.update_stance(self, true)
	roll_streaks.direction = Vector3(-facing, 0, 0)
	roll_streaks.restart()
	roll_burst.play(global_position, get_floor_normal() if is_on_floor() else Vector3.UP, false, quality == 0, .25, 1.9)
	emit_ground_dust(Vector3(-facing, .44, 0).normalized(), 9)
	roll_audio.play()
	Audio.vibrate(16)

func stop_roll() -> void:
	if not is_rolling():
		return
	roll_remaining = 0.0
	roll_cooldown = roll_recharge
	roll_streaks.emitting = false
	roll_audio.stop()

func _physics_process(dt: float) -> void:
	var roll_pressed := Input.is_action_just_pressed("roll")
	var jump_pressed := Input.is_action_just_pressed("jump")
	if Game.is_hit_stopped():
		jump_during_hit_stop = jump_during_hit_stop or jump_pressed
		if roll_pressed:
			buffered_roll_time = ROLL_BUFFER_WINDOW
		return
	jump_pressed = jump_pressed or jump_during_hit_stop
	jump_during_hit_stop = false
	wind_feather_time = maxf(0.0, wind_feather_time - dt)
	roll_pressed = roll_pressed or buffered_roll_time > 0.0
	buffered_roll_time = maxf(0.0, buffered_roll_time - dt)
	roll_cooldown = maxf(0.0, roll_cooldown - dt)
	if is_rolling():
		if roll_remaining <= dt:
			stop_roll()
		else:
			roll_remaining -= dt
	if is_instance_valid(cannon):
		Traversal.update_cannon(self, jump_pressed)
		return
	if recovery > 0:
		recovery = maxf(0,recovery-dt)
		$Visual.update_pose(&"Death", facing, 0, dt, 0)
		$Visual.death_arc(1.0 - recovery / .35)
		if recovery == 0:
			global_position = Game.checkpoint
			reset_physics_interpolation()
			health.restore()
			states.enter(&"Respawn")
			roll_cooldown = 0.0
			$Visual.scale = Vector3.ONE
			$Visual.reset_after_death()
			stun = 0
			jumps = 0
		return
	ledge_cooldown = maxf(0, ledge_cooldown - dt)
	if is_instance_valid(ledge):
		Traversal.update_ledge(self, Input.get_axis("left", "right"), dt, jump_pressed)
		return
	pole_cooldown = maxf(0, pole_cooldown - dt)
	if stun <= 0 and not is_rolling() and not is_instance_valid(pole):
		try_grab_pole()
	if is_instance_valid(pole):
		update_pole(Input.get_axis("left", "right"), dt, jump_pressed)
		return
	var floor_before := is_on_floor()
	update_magnet(dt)
	slope_slide = not is_rolling() and floor_before and get_floor_angle() > deg_to_rad(15.0 if slope_slide else 38.0)
	if floor_before and not (air_move == &"Bounce" and velocity.y > 0):
		stomp_chain = 0
		coyote = grace
		jumps = 0
	else:
		coyote = maxf(0,coyote-dt)
	if jump_pressed:
		buffered = buffer_window
	else:
		buffered = maxf(0.0, buffered - dt)
	stun = maxf(0,stun-dt)
	landing = maxf(0,landing-dt)
	chain_time = maxf(0, chain_time - dt)
	wall_time = maxf(0, wall_time - dt)
	var raw_axis := Input.get_axis("left", "right")
	var axis := raw_axis * lerpf(.5, 1.0, absf(raw_axis))
	var wants_crouch := Input.is_action_pressed("crouch")
	var crouch_pressed := Input.is_action_just_pressed("crouch")
	if floor_before and stun <= 0 and not is_rolling() and not belly_slide:
		if crouch_pressed and absf(velocity.x) >= run_speed * .85:
			sliding = true
			velocity.x = signf(velocity.x) * slide_speed
		elif not crouched and skid_direction == 0 and absf(velocity.x) >= run_speed * .5 and axis * velocity.x < -.1:
			skid_direction = signf(velocity.x)
	Grounded.update_stance(self, is_rolling() or sliding or belly_slide or (wants_crouch and floor_before))
	if stun <= 0:
		var wants_roll := roll_pressed and floor_before and roll_cooldown <= 0.0 and not is_rolling() and not belly_slide
		if floor_before and absf(raw_axis) > .1 and not wants_roll and not is_rolling() \
			and not sliding and not belly_slide and skid_direction == 0:
			facing = signf(axis)
		if not floor_before and crouch_pressed and air_move not in [&"PoundWindup", &"GroundPound"]:
			air_move = &"PoundWindup"
			pound_time = 0
			ground_jump_stage = 0
			wall_time = 0
		if air_move not in [&"PoundWindup", &"GroundPound"]:
			if buffered > 0 and (coyote > 0 or jumps < jump_capacity() or wall_time > 0):
				Airborne.try_jump(self, axis, wants_crouch)
			if Input.is_action_just_released("jump") and velocity.y > 2 and air_move not in [&"TripleJump", &"Backflip", &"SideFlip", &"Dive", &"AirKick"]:
				velocity.y *= .52
			if Input.is_action_just_pressed("dive"):
				Airborne.start_dive(self, floor_before and air_move == &"")
			if wants_roll and velocity.y <= 0.0 and air_move == &"":
				start_roll()
				buffered_roll_time = 0.0
		if is_rolling():
			var steering := facing * raw_axis * .12
			velocity.x = move_toward(velocity.x, facing * roll_speed * (1.0 + steering), 34.0 * dt)
		elif strike_index >= 0 and floor_before:
			Grounded.update_strike(self, dt)
		else:
			update_horizontal(axis, dt, floor_before)
	Airborne.update_vertical(self, dt)
	velocity.z = 0
	Airborne.update_glide(self, dt, floor_before)
	var wind := wind_at_player() * (.5 if floor_before else 1.0)
	if wind_feather_time > 0.0 and not floor_before and Input.is_action_pressed("jump") \
		and air_move not in [&"GroundPound", &"PoundWindup", &"Dive"]:
		velocity.y = maxf(velocity.y, -1.15 if not is_zero_approx(wind) else -2.5)
	velocity.x += wind
	var pre_velocity := velocity
	var rushing: bool = sliding or belly_slide or is_rolling() or air_move == &"Dive"
	var stepped := floor_before and not is_rolling() and air_move == &"" and pre_velocity.y <= 0 and Grounded.try_step_up(self, dt)
	var feet_before := global_position
	move_and_slide()
	if stepped:
		apply_floor_snap()
	if not is_on_wall():
		velocity.x -= wind
	Airborne.handle_wall(self, pre_velocity, floor_before, rushing)
	if not is_on_floor():
		if is_rolling():
			stop_roll()
			velocity.x = clampf(velocity.x, -run_speed, run_speed)
		sliding = false
		belly_slide = false
		skid_direction = 0
		strike_index = -1
		combo_buffered = false
	position.z = 0
	if position.y < -7:
		die()
		return
	if is_instance_valid(ledge):
		var previous_position := global_position
		global_position = ledge.to_global(ledge_local_hang)
		$Visual.soften_ledge_snap(global_basis.inverse() * (previous_position - global_position))
		var toward := signf(ledge.to_global(ledge_local_top).x - global_position.x)
		Traversal.show_ledge_pose(self, toward, dt)
		return
	if is_on_floor() and not floor_before:
		Grounded.handle_landing(self, pre_velocity)
	elif is_on_floor() or (not floor_before and pre_velocity.y < 0.0):
		Grounded.bounce_from_crate(self, not floor_before and pre_velocity.y < 0.0)
	if is_on_floor() and (is_rolling() or sliding or belly_slide or slope_slide or skid_direction != 0) and absf(velocity.x) > 2.0:
		slide_dust_timer -= dt
		if slide_dust_timer <= 0.0:
			emit_ground_dust(Vector3(-signf(velocity.x), 0.38, 0.0).normalized(), 7 if is_rolling() else 4)
			slide_dust_timer = 0.08 if is_rolling() else 0.10
	else:
		slide_dust_timer = 0.0
	var next := movement_pose()
	update_footsteps(next, absf(global_position.x - feet_before.x))
	states.enter(next)
	$Visual.update_pose(next,facing,absf(velocity.x),dt,health.shield,velocity.y,landing,strike_index,strike_time)

func update_footsteps(state: StringName, distance: float) -> void:
	if state not in [&"Walk", &"Run"] or absf(velocity.x) < .65:
		step_distance = 0.0
		return
	var spacing := 1.30 if state == &"Run" else .825
	step_distance += distance
	if step_distance < spacing:
		return
	step_distance = fposmod(step_distance, spacing)
	Audio.play(&"step", -11.0 if state == &"Run" else -15.0)
	if state == &"Run" and quality > 0:
		emit_ground_dust(Vector3(-facing, .32, 0.0).normalized(), 4)

func movement_pose() -> StringName:
	if stun > 0:
		return &"Hurt"
	if is_rolling():
		return &"Roll"
	if wall_time > 0:
		return &"WallSlide"
	if not is_on_floor():
		return Airborne.pose(self)
	return Grounded.pose(self)
