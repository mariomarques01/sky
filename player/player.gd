extends CharacterBody3D

const AirMotion = preload("res://player/states/air_motion.gd")
signal impact
signal ground_pound(point: Vector3)

const Grounded = preload("res://player/states/grounded.gd")
const Airborne = preload("res://player/states/airborne.gd")
const Traversal = preload("res://player/states/traversal.gd")

const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const ImpactRing = preload("res://environment/effects/ImpactRing.tscn")
var impact_ring: Node3D
var roll_burst: Node3D

const ComboPop = preload("res://environment/adventure/combo_pop.gd")
const ROLL_CHAIN_TIME := .4
const GroundDust = preload("res://environment/effects/GroundDust.tscn")
const GLIDE_DURATION := 2.5
var glide_time := GLIDE_DURATION
var gliding := false
@onready var magnet := $CrystalMagnet as Area3D

const WIND_FEATHER_DURATION := 6.0
const COMET_DURATION := 9.0
const Aura = preload("res://environment/effects/PowerAura.tscn")
var comet_time := 0.0
var comet_chain := 0
var comet_aura: MeshInstance3D
var travelling := false
var wind_feather_time := 0.0

const IMPACT_STOP_SECONDS := 0.05
const ROLL_HIT_STOP_SECONDS := 0.035
const ROLL_BUFFER_WINDOW := .15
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
@export_range(1.5, 2.5, .05) var roll_duration := 1.95
@export var roll_speed := 5.6
@export var roll_recharge := .45
var roll_remaining := 0.0
var roll_cooldown := 0.0
var roll_chain := 0
# A guided cannon keeps its arc until the next cannon, a jump or a landing.
var guided_flight := false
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
const CORNER_SLIP := .24
## Holding the roll button on the run turns it into a sprint, as long as it stays held.
const SPRINT_SPEED := 6.4
const SPRINT_JUMP := 1.09
const SPIN_LIFT := 3.4
const SPIN_BOUNCE := .92
const SPIN_GUARD := .3
const CHAIN_REWARD := 5
var sprinting := false
var spin_ready := true
var spin_guard := 0.0

var air_move: AirMotion.Move = AirMotion.Move.NONE
var chain_stage := 0
var chain_time := 0.0
var ground_jump_stage := 0
var wall_time := 0.0
var wall_direction := 0.0
var last_kick_wall: RID
var skid_direction := 0.0
var pound_time := 0.0
var slope_slide := false
var cannon: Node3D
var pole_height := 0.0
var pole: Node3D
var pole_cooldown := 0.0
var ledge: Node3D
var ledge_local_top := Vector3.ZERO
var ledge_local_hang := Vector3.ZERO
var ledge_elapsed := 0.0
var ledge_entry_speed := 0.0
var ledge_cooldown := 0.0
var standing_capsule: CapsuleShape3D
var capsule_query := PhysicsShapeQueryParameters3D.new()
var step_contact := KinematicCollision3D.new()
var ceiling_contact := KinematicCollision3D.new()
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
	roll_streaks.amount = [5, 11, 17][quality]
	roll_streaks.lifetime = [.19, .24, .30][quality]
	visual.set_quality(quality)

func _ready() -> void:
	Audio.setup_roll(roll_audio)
	set_quality(int(Save.data.get_value("video", "perfil", 1)))
	impact_ring = ImpactRing.instantiate() as Node3D
	impact_ring.top_level = true
	add_child(impact_ring)
	impact_ring.ring.show()
	RenderWarmup.stage(impact_ring, ImpactRing)
	impact_ring.ring.hide()
	comet_aura = Aura.instantiate() as MeshInstance3D
	comet_aura.position = Vector3(0, .75, -.4)
	add_child(comet_aura)
	RenderWarmup.stage(comet_aura, Aura)
	comet_aura.hide()
	roll_burst = ImpactRing.instantiate() as Node3D
	roll_burst.top_level = true
	add_child(roll_burst)
	standing_capsule = capsule.duplicate() as CapsuleShape3D
	magnet.monitoring = Powers.has(&"ima_cristal")
	Powers.granted.connect(enable_magnet)
	Powers.revoked.connect(disable_magnet)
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

func wind_at_player(ear_glide := false) -> float:
	var gust := 0.0
	for zone in wind_zones:
		if zone.overlaps_body(self) and (ear_glide or not zone.get_meta("requires_glide", false)):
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
	sprinting = false
	spin_ready = true
	guided_flight = false
	jump_during_hit_stop = false
	buffered_roll_time = 0.0
	stop_roll()
	cannon = null
	pole = null
	pole_cooldown = 0
	ledge = null
	ledge_cooldown = 0
	slope_slide = false
	air_move = AirMotion.Move.NONE
	chain_stage = 0
	chain_time = 0
	ground_jump_stage = 0
	wall_time = 0
	last_kick_wall = RID()
	skid_direction = 0
	pound_time = 0

func is_striking() -> bool:
	return is_rolling() or air_move == AirMotion.Move.GROUND_POUND

func start_comet() -> void:
	comet_time = COMET_DURATION
	comet_chain = 0
	Audio.start_theme(&"comet")

func stop_comet() -> void:
	comet_time = 0.0
	comet_aura.hide()
	Audio.stop_theme(&"comet")

func update_comet(dt: float) -> void:
	if comet_time <= 0.0:
		return
	comet_time -= dt
	if comet_time <= 0.0:
		stop_comet()
		return
	# The glow blinks in the last two seconds as a warning.
	comet_aura.visible = comet_time > 2.0 or fposmod(comet_time, .24) > .1
	var glow := comet_aura.get_active_material(0) as StandardMaterial3D
	glow.albedo_color = Color.from_hsv(fposmod(comet_time * .9, 1.0), .6, 1.0, .95)
	comet_aura.scale = Vector3.ONE * (1.85 + .14 * sin(comet_time * 16.0))

func register_comet_hit(point: Vector3) -> void:
	ComboPop.show_combo(get_parent(), point, comet_chain)
	roll_burst.play(point, Vector3.UP, false, quality == 0, .22, 1.25)
	impact.emit()
	Audio.play(&"stomp", -3.0)
	Audio.vibrate(18)

## Hands the body over to a burrow until the trip ends.
func begin_travel() -> void:
	reset_moves()
	velocity = Vector3.ZERO
	sliding = false
	travelling = true
	set_physics_process(false)

func end_travel() -> void:
	travelling = false
	health.shield = maxf(health.shield, 1.0)
	set_physics_process(true)

func hurt(source_x: float) -> void:
	if recovery == 0 and not travelling and not Game.is_hit_stopped() and health.hit():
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
	if comet_time > 0.0:
		stop_comet()
	Audio.play(&"fall", -2.0)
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
	air_move = AirMotion.Move.BOUNCE
	jumps = 1
func stomp_enemy(held: bool) -> int:
	var before := stomp_chain
	stomp_chain = mini(stomp_chain + 1, CHAIN_REWARD)
	ComboPop.show_combo(get_parent(), global_position, stomp_chain)
	# The fifth enemy in a row is worth a heart, once for each time in the air.
	if before < CHAIN_REWARD and stomp_chain == CHAIN_REWARD:
		Game.grant_chain_reward()
	bounce(jump_speed * 1.12 if held else 0.0)
	Game.hit_stop(IMPACT_STOP_SECONDS)
	impact.emit()
	Audio.play(&"stomp", 0.0, stomp_chain - 1)
	Audio.vibrate(28)
	return stomp_chain

func is_spinning() -> bool:
	return air_move == AirMotion.Move.SPIN

## A twirl gives a little lift and one safe bounce after another, even on spikes.
func start_spin() -> void:
	air_move = AirMotion.Move.SPIN
	spin_ready = false
	buffered_roll_time = 0.0
	ground_jump_stage = 0
	wall_time = 0.0
	velocity.y = maxf(velocity.y, SPIN_LIFT)
	Audio.play(&"spin")
	Audio.vibrate(12)
	roll_burst.play(global_position + Vector3.UP * .3, Vector3.UP, false, quality == 0, .24, 1.5)

func spin_bounce() -> void:
	velocity.y = jump_speed * (1.1 if Input.is_action_pressed("jump") else SPIN_BOUNCE)
	jumps = 1
	spin_ready = true
	spin_guard = SPIN_GUARD
	air_move = AirMotion.Move.SPIN
	Game.hit_stop(ROLL_HIT_STOP_SECONDS)
	impact.emit()
	roll_burst.play(global_position, Vector3.UP, false, quality == 0, .26, 1.7)
	Audio.play(&"kick")
	Audio.vibrate(20)

## Pressing roll close to the ground still rolls on landing.
func near_ground() -> bool:
	if velocity.y > 0.0:
		return false
	var reach := .2 - velocity.y * ROLL_BUFFER_WINDOW
	return not surface_between(global_position + Vector3.UP * .1, global_position + Vector3.DOWN * reach).is_empty()

func update_sprint(axis: float, grounded: bool) -> void:
	var wants := Input.is_action_pressed("roll") and axis * facing > .5 and stun <= 0.0 \
		and not is_rolling() and not sliding and not slope_slide and not crouched and skid_direction == 0.0
	if not wants or (not sprinting and not grounded):
		sprinting = false
	elif not sprinting and absf(velocity.x) >= run_speed * .8:
		sprinting = true
		Audio.play(&"dash")
		Audio.vibrate(14)
		roll_burst.play(global_position, get_floor_normal(), false, quality == 0, .25, 1.7)
		emit_ground_dust(Vector3(-facing, .4, 0).normalized(), 10)
	if sprinting:
		roll_streaks.direction = Vector3(-facing, 0, 0)
	roll_streaks.emitting = is_rolling() or sprinting

func jump_capacity() -> int:
	return 3 if Powers.has(&"salto_dourado") else 2

func update_horizontal(axis: float, dt: float, grounded: bool) -> void:
	if air_move in [AirMotion.Move.GROUND_POUND, AirMotion.Move.POUND_WINDUP]:
		velocity.x = 0
	elif guided_flight:
		return
	elif grounded and slope_slide and coyote > 0:
		var downslope := get_floor_normal().x
		velocity.x = clampf((velocity.x + downslope * 40.0 * dt) * exp(-2.5 * dt), -10, 10)
	elif grounded and sliding:
		velocity.x = move_toward(velocity.x, 0, slide_braking * dt)
		if absf(velocity.x) <= crouch_speed:
			sliding = false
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
		if not grounded and air_move == AirMotion.Move.LONG_JUMP:
			rate = 3.4
		velocity.x = move_toward(velocity.x, axis * (crouch_speed if crouched else (SPRINT_SPEED if sprinting else run_speed)),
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

func disable_magnet(power: StringName) -> void:
	if power == &"ima_cristal":
		reset_powers()

func is_rolling() -> bool:
	return roll_remaining > 0.0

func start_roll() -> void:
	roll_remaining = roll_duration
	sprinting = false
	roll_chain = 0
	slope_slide = false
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

func register_roll_hit(point: Vector3) -> void:
	# Each target keeps the roll alive, up to its full duration.
	roll_remaining = minf(roll_duration, roll_remaining + ROLL_CHAIN_TIME)
	ComboPop.show_combo(get_parent(), point, roll_chain)
	Game.hit_stop(ROLL_HIT_STOP_SECONDS)
	impact.emit()
	roll_burst.play(point, get_floor_normal() if is_on_floor() else Vector3.UP, false, quality == 0, .22, 1.25)
	emit_ground_dust(Vector3(-facing, .5, 0).normalized(), 12)
	Audio.play(&"stomp", -7.0)
	Audio.vibrate(22)

func stop_roll() -> void:
	if not is_rolling():
		return
	roll_remaining = 0.0
	roll_cooldown = roll_recharge
	roll_streaks.emitting = false
	sprinting = false
	roll_audio.stop()

func _physics_process(dt: float) -> void:
	var roll_pressed := Input.is_action_just_pressed("roll")
	var jump_pressed := Input.is_action_just_pressed("jump")
	var roll_tapped := roll_pressed
	if roll_pressed:
		buffered_roll_time = ROLL_BUFFER_WINDOW
	if Game.is_hit_stopped():
		jump_during_hit_stop = jump_during_hit_stop or jump_pressed
		return
	jump_pressed = jump_pressed or jump_during_hit_stop
	jump_during_hit_stop = false
	update_comet(dt)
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
	if floor_before and not (air_move == AirMotion.Move.BOUNCE and velocity.y > 0):
		stomp_chain = 0
		spin_ready = true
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
	spin_guard = maxf(0.0, spin_guard - dt)
	chain_time = maxf(0, chain_time - dt)
	wall_time = maxf(0, wall_time - dt)
	var raw_axis := Input.get_axis("left", "right")
	var axis := raw_axis * lerpf(.5, 1.0, absf(raw_axis))
	var wants_crouch := Input.is_action_pressed("crouch")
	var crouch_pressed := Input.is_action_just_pressed("crouch")
	if floor_before and stun <= 0 and not is_rolling():
		if crouch_pressed and absf(velocity.x) >= run_speed * .85:
			sliding = true
			velocity.x = signf(velocity.x) * slide_speed
		elif not crouched and skid_direction == 0 and absf(velocity.x) >= run_speed * .5 and axis * velocity.x < -.1:
			skid_direction = signf(velocity.x)
	Grounded.update_stance(self, is_rolling() or sliding or (wants_crouch and floor_before))
	if stun <= 0:
		var wants_roll := roll_pressed and floor_before and roll_cooldown <= 0.0 and not is_rolling()
		if floor_before and absf(raw_axis) > .1 and not wants_roll and not is_rolling() \
			and not sliding and skid_direction == 0:
			facing = signf(axis)
		if not floor_before and crouch_pressed and air_move not in [AirMotion.Move.POUND_WINDUP, AirMotion.Move.GROUND_POUND]:
			air_move = AirMotion.Move.POUND_WINDUP
			pound_time = 0
			ground_jump_stage = 0
			wall_time = 0
		if air_move not in [AirMotion.Move.POUND_WINDUP, AirMotion.Move.GROUND_POUND]:
			if buffered > 0 and (coyote > 0 or jumps < jump_capacity() or wall_time > 0):
				Airborne.try_jump(self, axis, wants_crouch)
			if Input.is_action_just_released("jump") and velocity.y > 2 and not guided_flight and air_move not in [AirMotion.Move.TRIPLE_JUMP, AirMotion.Move.BACKFLIP, AirMotion.Move.SIDE_FLIP, AirMotion.Move.SPIN]:
				velocity.y *= .52
			if wants_roll and velocity.y <= 0.0 and air_move == AirMotion.Move.NONE:
				start_roll()
				buffered_roll_time = 0.0
			elif roll_tapped and spin_ready and not floor_before and coyote <= 0.0 and not guided_flight \
				and not gliding and not near_ground():
				start_spin()
		if is_rolling():
			var steering := facing * raw_axis * .12
			velocity.x = move_toward(velocity.x, facing * roll_speed * (1.0 + steering), 34.0 * dt)
		else:
			update_sprint(raw_axis, floor_before)
			update_horizontal(axis, dt, floor_before)
	else:
		sprinting = false
	Airborne.update_vertical(self, dt)
	velocity.z = 0
	Airborne.update_glide(self, dt, floor_before)
	var wind := wind_at_player(gliding) * (.5 if floor_before else 1.0)
	if wind_feather_time > 0.0 and not floor_before and Input.is_action_pressed("jump") \
		and air_move not in [AirMotion.Move.GROUND_POUND, AirMotion.Move.POUND_WINDUP]:
		velocity.y = maxf(velocity.y, -1.15 if not is_zero_approx(wind) else -2.5)
	velocity.x += wind
	var pre_velocity := velocity
	var rushing: bool = sliding or is_rolling()
	var stepped := floor_before and not is_rolling() and air_move == AirMotion.Move.NONE and pre_velocity.y <= 0 and Grounded.try_step_up(self, dt)
	if velocity.y > 0.0:
		slip_past_ceiling(dt)
	var feet_before := global_position
	var grabbed := false
	move_and_slide()
	if stun <= 0.0 and not is_on_floor() and not is_rolling() and air_move not in [AirMotion.Move.GROUND_POUND, AirMotion.Move.POUND_WINDUP] \
		and absf(raw_axis) > .1 and not is_instance_valid(ledge):
		if Traversal.seek_ledge(self, signf(raw_axis)):
			grabbed = true
	if pre_velocity.y > 0.0 and is_on_ceiling():
		hit_ceiling()
	if is_on_floor() or is_on_wall():
		guided_flight = false
	if stepped:
		apply_floor_snap()
	if not is_on_wall() and not grabbed:
		velocity.x -= wind
	if not grabbed:
		Airborne.handle_wall(self, pre_velocity, floor_before, rushing)
	if not is_on_floor():
		if is_rolling():
			stop_roll()
			velocity.x = clampf(velocity.x, -run_speed, run_speed)
		sliding = false
		skid_direction = 0
	position.z = 0
	if position.y < Game.level.fall_limit:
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
	if is_on_floor() and (is_rolling() or sliding or slope_slide or skid_direction != 0) and absf(velocity.x) > 2.0:
		slide_dust_timer -= dt
		if slide_dust_timer <= 0.0:
			emit_ground_dust(Vector3(-signf(velocity.x), 0.38, 0.0).normalized(), 7 if is_rolling() else 4)
			slide_dust_timer = 0.08 if is_rolling() else 0.10
	else:
		slide_dust_timer = 0.0
	var next := movement_pose()
	update_footsteps(next, absf(global_position.x - feet_before.x))
	states.enter(next)
	$Visual.update_pose(next,facing,absf(velocity.x),dt,health.shield,velocity.y,landing)

## Slides around the corner of a block overhead instead of losing the whole jump to it.
func slip_past_ceiling(dt: float) -> void:
	var rise := Vector3.UP * velocity.y * dt
	if not test_move(global_transform, rise, ceiling_contact) or ceiling_contact.get_normal().y > -.5:
		return
	var block := ceiling_contact.get_collider() as Node
	if is_instance_valid(block) and block.has_method("take_head_hit"):
		return
	for offset: float in [.08, .16, CORNER_SLIP]:
		for side: float in [1.0, -1.0]:
			var shift := Vector3.RIGHT * offset * side
			if velocity.x * side < -.5 or test_move(global_transform, shift) \
				or test_move(global_transform.translated(shift), rise):
				continue
			global_position += shift
			visual.soften_ledge_snap(-shift)
			return

func hit_ceiling() -> void:
	for index in get_slide_collision_count():
		var contact := get_slide_collision(index)
		var block := contact.get_collider() as Node
		if contact.get_normal().y < -.5 and is_instance_valid(block) and block.has_method("take_head_hit"):
			block.take_head_hit(self)
			Audio.vibrate(14)
			return

func update_footsteps(state: StringName, distance: float) -> void:
	if state not in [&"Walk", &"Run"] or absf(velocity.x) < .65:
		step_distance = 0.0
		return
	var spacing := 1.30 if state == &"Run" else .825
	step_distance += distance
	if step_distance < spacing:
		return
	step_distance = fposmod(step_distance, spacing)
	Audio.play(Grounded.footstep(self), -11.0 if state == &"Run" else -15.0)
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
