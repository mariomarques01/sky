extends RefCounted

const AirMotion = preload("res://player/states/air_motion.gd")

static func footstep(player: CharacterBody3D) -> StringName:
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		var surface := contact.get_collider() as Node
		if contact.get_normal().y < .55 or not is_instance_valid(surface):
			continue
		if surface.is_in_group(&"wood"):
			return &"step_wood"
		if surface.is_in_group(&"grass") or surface.get("meadow") == true:
			return &"step_grass"
	return &"step_stone"

static func update_stance(player: CharacterBody3D, wants_crouch: bool) -> void:
	if wants_crouch == player.crouched:
		return
	if not wants_crouch:
		if not player.capsule_fits(player.global_position):
			return
	player.crouched = wants_crouch
	player.capsule.height = player.crouch_height if player.crouched else player.standing_capsule.height
	player.collision.position.y = player.capsule.height * .5

static func try_step_up(player: CharacterBody3D, dt: float) -> bool:
	var motion: Vector3 = Vector3(player.velocity.x * dt, 0, 0)
	if motion.length() < .001:
		return false
	if not player.test_move(player.global_transform, motion, player.step_contact) or player.step_contact.get_normal().y > .65:
		return false
	var obstacle: Node = player.step_contact.get_collider() as Node
	if is_instance_valid(obstacle) and obstacle.has_method("take_movement_hit"):
		return false
	var lift := Vector3.UP * .36
	var raised: Transform3D = player.global_transform.translated(lift)
	var forward: Vector3 = Vector3.RIGHT * signf(motion.x) * maxf(motion.length(), player.capsule.radius + .06)
	if player.test_move(player.global_transform, lift) or player.test_move(raised, forward):
		return false
	if not player.test_move(raised.translated(forward), -lift, player.step_contact) or player.step_contact.get_normal().y < .7:
		return false
	var height: float = lift.y + player.step_contact.get_travel().y
	if height < .008 or height > lift.y:
		return false
	player.global_position.y += height + .004
	player.visual.soften_step(height)
	return true

static func bounce_from_crate(player: CharacterBody3D, descending_in_air: bool) -> bool:
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		var surface := contact.get_collider() as Node
		if is_instance_valid(surface) and surface.is_in_group("surprise_crate") and surface.break_from_above(contact, descending_in_air):
			player.bounce()
			return true
	return false

static func handle_landing(player: CharacterBody3D, incoming: Vector3) -> void:
	player.glide_time = player.GLIDE_DURATION
	player.gliding = false
	if player.air_move == AirMotion.Move.GROUND_POUND:
		Game.hit_stop(player.IMPACT_STOP_SECONDS)
		Audio.play(&"pound")
		Audio.vibrate(40)
		var low: bool = player.quality == 0
		player.emit_ground_dust(Vector3.UP, 13)
		var grass := false
		for index in player.get_slide_collision_count():
			var contact := player.get_slide_collision(index)
			var surface := contact.get_collider() as Node
			if contact.get_normal().y > .7 and is_instance_valid(surface):
				grass = surface.get("meadow") == true or surface.is_in_group("grass")
				break
		player.impact_ring.play(player.global_position, player.get_floor_normal(), grass, low)
	elif incoming.y <= -2.8:
		Audio.play(&"land", -4.0)
		player.emit_ground_dust(Vector3.UP, 7)
	player.visual.register_landing(absf(incoming.y))
	player.landing = .08
	player.wall_time = 0
	player.last_kick_wall = RID()
	player.chain_stage = player.ground_jump_stage
	player.chain_time = player.CHAIN_WINDOW if player.chain_stage > 0 else 0.0
	player.ground_jump_stage = 0
	if player.air_move == AirMotion.Move.GROUND_POUND:
		player.ground_pound.emit(player.global_position)
		for target in player.get_tree().get_nodes_in_group("slam_target"):
			if target is Node3D and target.global_position.distance_to(player.global_position) <= 1.45:
				if target.has_method("take_ground_pound"):
					target.call("take_ground_pound", player)
				else:
					target.call("take_movement_hit")
		player.stun = maxf(player.stun, .12)
	if player.air_move == AirMotion.Move.GROUND_POUND or -incoming.y >= 12.0:
		player.impact.emit()
	player.air_move = AirMotion.Move.NONE
	if bounce_from_crate(player, incoming.y < 0.0):
		return
	for index in player.get_slide_collision_count():
		var contact := player.get_slide_collision(index)
		var surface := contact.get_collider() as Node
		if contact.get_normal().y <= .7 or not is_instance_valid(surface):
			continue
		if surface.has_method("bounce_strength"):
			player.bounce(float(surface.call("bounce_strength")))
			break

static func pose(player: CharacterBody3D) -> StringName:
	if player.slope_slide:
		return &"SlopeSlide"
	if player.skid_direction != 0:
		return &"Skid"
	if player.sliding:
		return &"Slide"
	if player.crouched:
		return &"Crouch"
	if player.landing > 0:
		return &"Landing"
	if absf(player.velocity.x) > player.run_speed * .85:
		return &"Run"
	if absf(player.velocity.x) > .1:
		return &"Walk"
	return &"Idle"
