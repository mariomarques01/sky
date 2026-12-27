extends RefCounted

const AirMotion = preload("res://player/states/air_motion.gd")

const LEDGE_REACH := .34
const LEDGE_HIGHEST := 1.34
const LEDGE_VAULT := .5
const LEDGE_MAX_RISE := 1.4
const LEDGE_CLIMB_DELAY := .2

## Looks for a corner beside the player on every airborne frame, touching it or not.
## A corner at chest height is grabbed. One just above the feet is vaulted at once.
static func seek_ledge(player: CharacterBody3D, toward: float) -> bool:
	if player.ledge_cooldown > 0 or player.velocity.y > LEDGE_MAX_RISE or player.crouched \
		or player.guided_flight or player.gliding:
		return false
	var feet: Vector3 = player.global_position
	var radius: float = player.standing_capsule.radius
	var direction := Vector3.RIGHT * toward
	for reach: float in [radius + .08, radius + .2, radius + LEDGE_REACH]:
		var probe: Vector3 = feet + direction * reach
		var top: Dictionary = player.surface_between(probe + Vector3.UP * LEDGE_HIGHEST, probe + Vector3.UP * .04)
		if top.is_empty() or top.normal.y < .85 or not is_instance_valid(top.collider) \
			or top.collider is RigidBody3D or top.collider.has_method("bounce_strength") or top.collider.has_method("take_movement_hit"):
			continue
		var height: float = top.position.y - feet.y
		# A jump that will clear the corner on its own is left alone.
		if player.velocity.y > 0.0 and height < pow(player.velocity.y, 2.0) / (2.0 * player.gravity):
			return false
		# The side of the corner tells where the body hangs.
		var level: float = top.position.y - .06
		var side: Dictionary = player.surface_between(Vector3(feet.x, level, feet.z), Vector3(probe.x + toward * .05, level, feet.z))
		if side.is_empty() or side.normal.x * toward > -.6:
			continue
		var landing := Vector3(side.position.x + toward * (radius + .06), top.position.y + .02, 0)
		if not player.capsule_fits(landing):
			continue
		player.ledge = top.collider as Node3D
		player.ledge_local_top = player.ledge.to_local(landing)
		player.ledge_entry_speed = maxf(player.velocity.x * toward, 0.0)
		player.ledge_elapsed = 0
		player.wall_time = 0
		if height <= LEDGE_VAULT:
			climb(player, toward)
			return true
		# Not worth hanging from a step the player could simply walk up to.
		var hang := Vector3(side.position.x - toward * (radius + .012), top.position.y - .95, 0)
		if not player.surface_between(feet, feet - Vector3.UP * .5).is_empty() \
			or not player.surface_between(hang, hang - Vector3.UP * .36).is_empty() or not hang_fits(player, hang):
			player.ledge = null
			return false
		player.ledge_local_hang = player.ledge.to_local(hang)
		player.velocity = Vector3.ZERO
		player.air_move = AirMotion.Move.NONE
		player.facing = toward
		Audio.play(&"step_stone", -5.0)
		Audio.vibrate(10)
		return true
	return false

static func hang_fits(player: CharacterBody3D, hang: Vector3) -> bool:
	return player.capsule_fits(hang + Vector3.UP * .01)

## Puts the player on top and keeps the run going, so a corner never kills the pace.
static func climb(player: CharacterBody3D, toward: float) -> void:
	var visual_start: Vector3 = player.visual.global_position
	var vaulting: bool = player.ledge_elapsed <= 0.0
	player.global_position = player.ledge.to_global(player.ledge_local_top)
	player.visual.start_ledge_climb(player.to_local(visual_start))
	player.ledge = null
	player.ledge_cooldown = .12
	player.landing = .08
	player.buffered = 0
	player.jumps = 0
	player.coyote = player.grace
	player.air_move = AirMotion.Move.NONE
	player.glide_time = player.GLIDE_DURATION
	player.last_kick_wall = RID()
	var holding: bool = Input.get_axis("left", "right") * toward > .2
	var pace: float = maxf(player.ledge_entry_speed, player.run_speed * .6) if vaulting else player.run_speed * .55
	player.velocity = Vector3(toward * minf(pace, player.run_speed) if holding else 0.0, 0, 0)
	player.emit_ground_dust(Vector3(-toward, .5, 0).normalized(), 5)

static func update_ledge(player: CharacterBody3D, axis: float, dt: float, jump_pressed: bool) -> void:
	player.ledge_elapsed += dt
	var top: Vector3 = player.ledge.to_global(player.ledge_local_top)
	player.global_position = player.ledge.to_global(player.ledge_local_hang)
	var toward: float = signf(top.x - player.global_position.x)
	if Input.is_action_just_pressed("crouch") or (player.ledge_elapsed >= .2 and axis * toward < -.2):
		player.ledge = null
		player.ledge_cooldown = .35
	elif jump_pressed or (player.ledge_elapsed >= LEDGE_CLIMB_DELAY and axis * toward > .2):
		if player.capsule_fits(top):
			climb(player, toward)
	show_ledge_pose(player, toward, dt)

static func show_ledge_pose(player: CharacterBody3D, toward: float, dt: float) -> void:
	player.states.enter(&"LedgeHang")
	player.visual.update_pose(&"LedgeHang", toward, 0, dt, player.health.shield)

static func try_grab_pole(player: CharacterBody3D) -> void:
	if player.pole_cooldown > 0 or not Input.is_action_pressed("climb"):
		return
	for anchor: Node3D in player.climb_poles:
		var is_vine := anchor.is_in_group("swing_vine")
		var offset: Vector3 = anchor.to_local(player.global_position) if is_vine else player.global_position - anchor.global_position
		var reach := .84 if is_vine else .55
		var lowest := -.62 if is_vine else -.1
		if absf(offset.x) <= reach and offset.y >= lowest and offset.y <= 2.9:
			player.pole_height = maxf(0.0, offset.y)
			player.pole = anchor
			reset_pole_motion(player)
			return

static func reset_pole_motion(player: CharacterBody3D) -> void:
	player.velocity = Vector3.ZERO
	player.air_move = AirMotion.Move.NONE
	player.coyote = 0
	player.chain_time = 0
	player.ground_jump_stage = 0
	player.wall_time = 0
	player.stop_roll()

static func update_pole(player: CharacterBody3D, axis: float, dt: float, jump_pressed: bool) -> void:
	var anchor: Vector3 = player.pole.global_position
	if jump_pressed:
		player.pole = null
		player.pole_cooldown = .4
		player.facing = signf(axis) if absf(axis) > .1 else player.facing
		player.velocity = Vector3(player.facing * 5.6, player.jump_speed * 1.36, 0)
		player.jumps = 1
		player.air_move = AirMotion.Move.POLE_JUMP
		return
	var climb_speed := 0.0
	if Input.is_action_pressed("climb"):
		climb_speed = 1.9
	elif Input.is_action_pressed("crouch"):
		climb_speed = -3.6
	var height: float = clampf(player.global_position.y + climb_speed * dt, anchor.y, anchor.y + 2.9)
	var feet := Vector3(anchor.x, height, 0)
	if player.pole.is_in_group("swing_vine"):
		player.pole_height = clampf(player.pole_height + climb_speed * dt, 0.0, 2.9)
		feet = player.pole.to_global(Vector3.UP * player.pole_height)
		height = anchor.y + player.pole_height
	if player.capsule_fits(feet):
		player.global_position = feet
	if climb_speed < 0 and height <= anchor.y:
		player.pole = null
		player.pole_cooldown = .4
	player.states.enter(&"Climb")
	player.visual.update_pose(&"Climb", player.facing, absf(climb_speed), dt, player.health.shield)

static func update_cannon(player: CharacterBody3D, jump_pressed: bool) -> void:
	if not jump_pressed and not player.cannon.ready_to_autofire():
		return
	player.guided_flight = player.cannon.is_guided()
	player.velocity = player.cannon.fire()
	player.cannon = null
	player.facing = signf(player.velocity.x)
	player.air_move = AirMotion.Move.JUMP
	player.jumps = 1
	player.coyote = 0
