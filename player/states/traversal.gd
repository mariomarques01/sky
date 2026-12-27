extends RefCounted

const AirMotion = preload("res://player/states/air_motion.gd")

static func try_ledge(player: CharacterBody3D, normal: Vector3) -> bool:
	if player.ledge_cooldown > 0 or player.velocity.y > 0 or player.crouched:
		return false
	var probe: Vector3 = player.global_position - Vector3.RIGHT * signf(normal.x) * (player.capsule.radius + .22)
	var top: Dictionary = player.surface_between(probe + Vector3.UP * 1.32, probe + Vector3.UP * .72)
	if top.is_empty() or top.normal.y < .85 or not player.capsule_fits(top.position + Vector3.UP * .02):
		return false
	if not player.surface_between(player.global_position, player.global_position - Vector3.UP * .33).is_empty():
		return false
	player.ledge = top.collider as Node3D
	if not is_instance_valid(player.ledge):
		return false
	var hang: Vector3 = player.global_position
	hang.y = top.position.y - .95
	player.ledge_local_top = player.ledge.to_local(top.position + Vector3.UP * .02)
	player.ledge_local_hang = player.ledge.to_local(hang)
	player.ledge_elapsed = 0
	player.velocity = Vector3.ZERO
	player.wall_time = 0
	player.air_move = AirMotion.Move.NONE
	return true

static func update_ledge(player: CharacterBody3D, axis: float, dt: float, jump_pressed: bool) -> void:
	player.ledge_elapsed += dt
	var top: Vector3 = player.ledge.to_global(player.ledge_local_top)
	player.global_position = player.ledge.to_global(player.ledge_local_hang)
	var toward: float = signf(top.x - player.global_position.x)
	if Input.is_action_just_pressed("crouch") or (player.ledge_elapsed >= .2 and axis * toward < -.2):
		player.ledge = null
		player.ledge_cooldown = .35
	elif jump_pressed or (player.ledge_elapsed >= .33 and axis * toward > .2):
		if player.capsule_fits(top):
			var visual_start: Vector3 = player.visual.global_position
			player.global_position = top
			player.visual.start_ledge_climb(player.to_local(visual_start))
			player.ledge = null
			player.ledge_cooldown = .35
			player.landing = .08
			player.buffered = 0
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
