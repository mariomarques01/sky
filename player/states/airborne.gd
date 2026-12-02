extends RefCounted

const Grounded = preload("res://player/states/grounded.gd")
const Traversal = preload("res://player/states/traversal.gd")

static func try_jump(player: CharacterBody3D, axis: float, wants_crouch: bool) -> void:
	Grounded.update_stance(player, false)
	if player.crouched:
		return
	if player.is_on_floor():
		player.visual.anticipate_jump()
	var speed := absf(player.velocity.x)
	player.air_move = &"Jump"
	player.ground_jump_stage = 0
	if player.wall_time > 0:
		player.velocity = Vector3(player.wall_direction * 5.6, player.jump_speed * 1.36, 0)
		player.facing = player.wall_direction
		player.air_move = &"WallKick"
	elif player.coyote <= 0:
		if player.jumps >= 2 and Powers.has(&"salto_dourado"):
			player.velocity.y = player.jump_speed * 1.1
			player.air_move = &"GoldenJump"
		else:
			player.velocity.y = player.jump_speed * player.double_jump_multiplier
			player.air_move = &"DoubleJump"
	elif player.belly_slide or player.is_rolling():
		player.velocity.y = player.jump_speed * .82
		player.air_move = &"Rollout"
	elif wants_crouch or player.sliding:
		if speed > 2.34:
			player.velocity.x = clampf(player.velocity.x * 1.5, -10.0, 10.0)
			player.velocity.y = player.jump_speed * .71
			player.air_move = &"LongJump"
		else:
			player.velocity.x = -player.facing * 3.3
			player.velocity.y = player.jump_speed * 1.36
			player.air_move = &"Backflip"
	elif player.skid_direction != 0:
		player.facing = signf(axis) if absf(axis) > .1 else -player.skid_direction
		player.velocity = Vector3(player.facing * 1.9, player.jump_speed * 1.36, 0)
		player.air_move = &"SideFlip"
	else:
		player.ground_jump_stage = 1
		player.velocity.y = player.jump_speed
		if player.chain_time > 0 and player.chain_stage == 1 and speed >= 1.0:
			player.ground_jump_stage = 2
			player.velocity.y = player.jump_speed * 1.18
			player.air_move = &"ChainJump"
		elif player.chain_time > 0 and player.chain_stage == 2 and speed >= 4.1:
			player.ground_jump_stage = 3
			player.velocity.y = player.jump_speed * 1.5
			player.air_move = &"TripleJump"
	match player.air_move:
		&"GoldenJump": player.jumps = 3
		&"DoubleJump": player.jumps = 2
		_: player.jumps = 1
	player.sliding = false
	player.belly_slide = false
	player.strike_index = -1
	player.combo_buffered = false
	player.skid_direction = 0
	player.wall_time = 0
	player.buffered = 0
	player.coyote = 0
	player.chain_time = 0
	player.stop_roll()
	match player.air_move:
		&"GoldenJump":
			Audio.play(&"golden_jump")
		&"DoubleJump":
			Audio.play(&"double_jump")
		&"TripleJump":
			Audio.play(&"triple_jump")
		&"WallKick":
			Audio.play(&"wall_kick")
		_:
			Audio.play(&"jump")

static func start_dive(player: CharacterBody3D, grounded: bool) -> void:
	if player.dive_used or player.crouched or player.is_rolling():
		return
	var speed := absf(player.velocity.x)
	if grounded and speed < player.run_speed * .87:
		if player.strike_index < 0:
			player.strike_index = 0
			player.strike_time = 0
			player.chain_time = 0
		elif player.strike_index < 2:
			player.combo_buffered = true
		return
	player.dive_used = true
	player.chain_time = 0
	player.ground_jump_stage = 0
	player.coyote = 0
	player.wall_time = 0
	player.skid_direction = 0
	if not grounded and speed < player.run_speed * .87:
		player.air_move = &"AirKick"
		player.velocity.y = 4.9
		return
	player.air_move = &"Dive"
	Audio.play(&"dive")
	player.velocity.x = player.facing * minf(speed + 3.52, 10.5)
	player.velocity.y = 4.9 if grounded else maxf(player.velocity.y, 0.0)

static func handle_wall(player: CharacterBody3D, pre_velocity: Vector3, grounded_before: bool, rushing: bool) -> void:
	if not player.is_on_wall() or absf(player.get_wall_normal().x) <= .7:
		return
	var normal := player.get_wall_normal()
	var incoming := -pre_velocity.dot(normal)
	var grip_wall := false
	var broke_crate := false
	var solid_wall := false
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		var target := contact.get_collider()
		if contact.get_normal().dot(normal) >= .9:
			if incoming > 1.0 and player.is_rolling() and is_instance_valid(target) and (target.is_in_group(&"surprise_crate") or target.is_in_group(&"roll_crate")):
				if target.is_in_group(&"roll_crate"):
					target.take_roll_hit()
				else:
					target.take_movement_hit()
				broke_crate = true
				continue
			solid_wall = true
			if target is Node and target.is_in_group(&"grip_wall"):
				grip_wall = true
		if incoming > 1.0 and player.is_striking() and is_instance_valid(target) and target.has_method("take_movement_hit"):
			target.call("take_movement_hit")
	if broke_crate and not solid_wall:
		player.velocity.x = pre_velocity.x
		return
	if rushing:
		var roll_bonk: bool = player.is_rolling()
		player.stop_roll()
		if roll_bonk and player.is_on_floor():
			player.stun = .12
			player.velocity.x = signf(normal.x) * 1.2
		player.sliding = false
		player.belly_slide = false
		if not player.is_on_floor() and player.air_move != &"GroundPound":
			player.air_move = &"Bonk"
			player.velocity.x = signf(normal.x) * 2.4
			player.velocity.y = minf(player.velocity.y, 1.5)
		Audio.play(&"land", -8.0)
		player.impact.emit()
	elif not player.is_on_floor() and player.air_move not in [&"GroundPound", &"PoundWindup"]:
		var holding_wall := Input.get_axis("left", "right") * normal.x < -.1
		if not grounded_before and holding_wall and incoming > 0.0 and player.velocity.x * normal.x > 0.0:
			player.velocity.x = 0.0
		if incoming < 3.3 and not (grip_wall and holding_wall):
			return
		if holding_wall and Traversal.try_ledge(player, normal):
			return
		for index in player.get_slide_collision_count():
			var contact := player.get_slide_collision(index)
			if contact.get_normal().dot(normal) < .9 or contact.get_collider_rid() == player.last_kick_wall:
				continue
			player.last_kick_wall = contact.get_collider_rid()
			player.wall_direction = signf(normal.x)
			player.wall_time = player.WALL_WINDOW
			player.ground_jump_stage = 0
			break

static func update_vertical(player: CharacterBody3D, dt: float) -> void:
	if player.air_move == &"PoundWindup":
		player.pound_time += dt
		player.velocity.y = maxf(0, 4.5 * (1.0 - player.pound_time / .333))
		if player.pound_time >= player.POUND_WINDUP:
			player.air_move = &"GroundPound"
			player.velocity.y = -11.72
	else:
		var gravity_scale: float = .5 if player.air_move == &"LongJump" else 1.0
		player.velocity.y = maxf(-18, player.velocity.y - player.gravity * gravity_scale * dt)
		if player.wall_time > 0:
			player.velocity.y = maxf(player.velocity.y, -2.5)

static func update_glide(player: CharacterBody3D, dt: float, grounded: bool) -> void:
	var can_glide: bool = not grounded and player.velocity.y < 0.0 and player.wall_time <= 0.0 and not player.is_on_wall() \
		and player.stun <= 0.0 and player.glide_time > 0.0 \
		and player.air_move not in [&"GroundPound", &"PoundWindup", &"Dive"] \
		and Input.is_action_pressed("jump") and Powers.has(&"orelhas")
	if can_glide:
		if not player.gliding:
			Audio.play(&"ear_glide", -8.0)
		player.glide_time = maxf(0.0, player.glide_time - dt)
		player.velocity.y = maxf(player.velocity.y, -2.2)
	player.gliding = can_glide

static func pose(player: CharacterBody3D) -> StringName:
	if player.gliding:
		return &"Glide"
	var move: StringName = player.air_move
	if move == &"" or (move == &"Jump" and player.velocity.y <= 0.0):
		return &"Fall"
	return move
