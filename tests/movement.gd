extends Node3D

@onready var player: CharacterBody3D = $Player
var failures := 0
var impacts := 0

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func reset_at(feet: Vector3) -> void:
	for action in ["left", "right", "jump", "crouch", "dive", "climb", "roll"]:
		Input.action_release(action)
	player.reset_moves()
	player.buffered = 0
	player.coyote = 0
	player.jumps = 0
	player.stun = 0
	player.landing = 0
	player.roll_cooldown = 0.0
	player.position = feet
	player.velocity = Vector3.ZERO
	await frames(5)

func wait_for_ground() -> bool:
	for index in 120:
		if player.is_on_floor():
			return true
		await frames(1)
	return false

func jump() -> void:
	Input.action_press("jump")
	await frames(2)

func add_block(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	add_child(body)
	body.position = center
	return body

func check_roll() -> void:
	await reset_at(Vector3.ZERO)
	player.facing = 1.0
	Input.action_press("roll")
	await frames(3)
	Input.action_press("left", .6)
	await frames(15)
	Input.action_release("roll")
	check(player.is_rolling() and player.crouched and player.facing == 1.0
		and player.velocity.x > player.roll_speed * .86 and player.velocity.x < player.roll_speed, "rolo mantém sentido e abaixa a cápsula")
	check(not player.is_striking() and player.roll_audio.playing, "rolo tem áudio e não é ataque genérico")
	Input.action_release("left")
	await jump()
	check(not player.is_rolling() and not player.crouched and player.velocity.y > 0.0
		and not player.roll_audio.playing, "pulo encerra o rolo e seu áudio")

	await reset_at(Vector3(38.5, 0, 0))
	player.facing = 1.0
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	while player.is_rolling():
		await frames(1)
	check(player.stun > 0.0 and player.velocity.x < 0.0, "parede interrompe rolo com recuo")
	Input.action_press("roll")
	await frames(10)
	check(not player.is_rolling() and player.roll_cooldown > 0.0, "recarga impede outro rolo imediato")

	await reset_at(Vector3.ZERO)
	player.facing = 1.0
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	await frames(125)
	check(not player.is_rolling() and not player.crouched, "rolo termina sozinho e restaura a cápsula")

	await reset_at(Vector3(99.1, 0, 0))
	player.facing = 1.0
	Input.action_press("roll")
	await frames(25)
	check(not player.is_on_floor() and not player.is_rolling() and absf(player.velocity.x) <= player.run_speed,
		"rolo termina na borda sem manter impulso extra no ar")

func check_inputs_after_hit_stop() -> void:
	await reset_at(Vector3.ZERO)
	player.facing = -1.0
	Game.hit_stop(.12)
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	check(Game.is_hit_stopped() and not player.is_rolling(), "rolo aguarda o fim do hit-stop")
	while Game.is_hit_stopped():
		await frames(1)
	await frames(2)
	check(player.is_rolling() and player.velocity.x < 0.0, "toque de rolo é consumido após hit-stop")

	await reset_at(Vector3.ZERO)
	Game.hit_stop(.12)
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	check(Game.is_hit_stopped() and player.is_on_floor(), "pulo aguarda o fim do hit-stop")
	while Game.is_hit_stopped():
		await frames(1)
	await frames(2)
	check(player.velocity.y > 0.0 and not player.is_on_floor(), "pulo solto durante hit-stop ainda dispara")

func check_items() -> void:
	await reset_at(Vector3.ZERO)
	var feather := preload("res://collectibles/items/WindFeather.tscn").instantiate() as Area3D
	add_child(feather)
	await frames(4)
	check(not is_instance_valid(feather) and player.wind_feather_time > 5.8, "Pluma de Vento dura seis segundos")
	await reset_at(Vector3(0, 4, 0))
	Input.action_press("jump")
	await frames(2)
	player.velocity.y = -8.0
	await frames(2)
	check(is_equal_approx(player.velocity.y, -2.5), "Pluma limita a queda ao segurar salto")
	player.wind_feather_time = .01
	await frames(4)
	check(player.wind_feather_time == 0.0 and player.velocity.y < -2.5, "planeio termina quando a Pluma expira")

	await reset_at(Vector3.ZERO)
	var shell := preload("res://collectibles/items/CrystalShell.tscn").instantiate() as Area3D
	add_child(shell)
	await frames(4)
	var previous_health: int = Game.health
	player.health.shield = 0.0
	check(not is_instance_valid(shell) and player.health.crystal_guard, "coleta da Casca de Cristal")
	player.hurt(-1.0)
	check(Game.health == previous_health and not player.health.crystal_guard, "Casca absorve um golpe")
	player.health.shield = 0.0
	player.hurt(-1.0)
	check(Game.health == previous_health - 1, "segundo golpe causa dano sem a Casca")
	player.health.restore()

func check_single_jump_gap() -> void:
	add_block(Vector3(-15.5, 2.5, 0), Vector3(5, 1, 2))
	add_block(Vector3(-9.09, 3.12, 0), Vector3(3, 1, 2))
	await reset_at(Vector3(-16, 3, 0))
	Input.action_press("right")
	while player.position.x < -13.15 and player.is_on_floor():
		await frames(1)
	await jump()
	var single_jump: bool = player.air_move == &"Jump"
	await frames(2)
	check(await wait_for_ground() and single_jump and player.position.x > -10.59
		and absf(player.position.y - 3.62) < .05, "salto simples cruza vão de 2,41 com desnível de 0,62")

func check_crate_landings() -> void:
	var scene := preload("res://worlds/world_01/level_01/expansion/SurpriseCrate.tscn")
	for offset: float in [-.9, -.7, -.4, .4, .7, .9]:
		var crate := scene.instantiate() as StaticBody3D
		add_child(crate)
		crate.position = Vector3(-30, 0, 0)
		await reset_at(crate.position + Vector3(offset, 2.4, 0))
		var bounced := false
		var paused_for_impact := false
		for frame in 60:
			await frames(1)
			bounced = bounced or player.air_move == &"Bounce"
			paused_for_impact = paused_for_impact or Game.is_hit_stopped()
		if absf(offset) < .9:
			check(not is_instance_valid(crate) and bounced and not paused_for_impact,
				"quebra e quica sem hit-stop ao pousar a %+.1f do centro" % offset)
		else:
			check(is_instance_valid(crate) and player.is_on_floor() and absf(player.position.y) < .02,
				"cai ao lado da caixa intacta a %+.1f do centro" % offset)
		if is_instance_valid(crate):
			crate.queue_free()
			await frames(1)

	var side_crate := scene.instantiate() as StaticBody3D
	add_child(side_crate)
	side_crate.position = Vector3(-30, 0, 0)
	await reset_at(side_crate.position + Vector3(-1.2, .55, 0))
	player.velocity.x = player.run_speed
	Input.action_press("right")
	var hit_side := false
	for frame in 12:
		await frames(1)
		hit_side = hit_side or (player.is_on_wall() and player.get_wall_normal().x < -.9)
	check(hit_side and is_instance_valid(side_crate) and not side_crate.get("broken"),
		"contato lateral durante a queda conserva a caixa")
	if is_instance_valid(side_crate):
		side_crate.queue_free()
		await frames(1)

	var low_crate := scene.instantiate() as StaticBody3D
	add_child(low_crate)
	low_crate.position = Vector3(-30, 0, 0)
	await reset_at(low_crate.position + Vector3(.4, .825, 0))
	check(player.air_move == &"Bounce", "pouso suave no topo quebra a caixa e quica")
	await frames(16)
	check(not is_instance_valid(low_crate), "caixa quebrada no pouso suave libera a passagem")

func check_grounded_poses() -> void:
	await reset_at(Vector3(0, 0, 0))
	Input.action_press("right")
	await frames(35)
	Input.action_release("right")
	await frames(26)
	var visual := player.get_node("Visual")
	var rig: Skeleton3D = visual.rig
	var left := rig.find_bone("mixamorig_LeftFoot")
	var right := rig.find_bone("mixamorig_RightFoot")
	var knee := rig.find_bone("mixamorig_LeftLeg")
	var hips := rig.find_bone("mixamorig_Hips")
	var idle_hips := rig.get_bone_global_pose(hips).origin
	var idle_left := rig.get_bone_global_pose(left).origin
	var idle_right := rig.get_bone_global_pose(right).origin
	check(visual.pose_name == &"Idle" and absf(idle_left.y - idle_right.y) < .012,
		"ao parar, os dois pés voltam ao chão")

	Input.action_press("crouch")
	await frames(15)
	var crouch_hips := rig.get_bone_global_pose(hips).origin
	check(crouch_hips.y < idle_hips.y - .20 and rig.get_bone_global_pose(knee).origin.z > .16,
		"agachamento dobra quadril e joelho")
	check(visual.explorer.scale.is_equal_approx(Vector3.ONE)
		and absf(rig.get_bone_global_pose(left).origin.y - idle_left.y) < .014
		and absf(rig.get_bone_global_pose(right).origin.y - idle_right.y) < .014,
		"agachamento mantém proporções e pés apoiados")
	Input.action_release("crouch")

func _ready() -> void:
	player.ground_pound.connect(func(_point: Vector3) -> void: impacts += 1)
	await reset_at(Vector3.ZERO)

	Input.action_press("right")
	await frames(26)
	await jump()
	var first_impulse: float = player.velocity.y
	Input.action_release("jump")
	await frames(3)
	var second_takeoff: Vector3 = player.position
	await jump()
	check(player.air_move == &"DoubleJump" and player.velocity.y > first_impulse,
		"segundo impulso no ar é mais forte")
	var visual := player.get_node("Visual")
	var stays_straight := true
	var rise := 0.0
	for index in 25:
		stays_straight = stays_straight and player.velocity.x > 0 and absf(player.position.z) < .001 \
			and visual.explorer.quaternion.angle_to(Quaternion.IDENTITY) < .001
		rise = maxf(rise, player.position.y - second_takeoff.y)
		await frames(1)
	check(stays_straight and rise > 1.85, "salto duplo sobe em linha reta e sem giro")
	Input.action_release("jump")

	await reset_at(Vector3(-25, 0, 0))
	Input.action_press("right")
	await frames(28)
	for expected in [&"Jump", &"ChainJump", &"TripleJump"]:
		await jump()
		check(player.air_move == expected, String(expected))
		await frames(10)
		Input.action_release("jump")
		check(await wait_for_ground(), "pouso do salto encadeado")

	await reset_at(Vector3.ZERO)
	Input.action_press("crouch")
	await frames(2)
	await jump()
	check(player.air_move == &"Backflip" and player.velocity.y > 9 and player.velocity.x < 0, "mortal para trás")

	await reset_at(Vector3.ZERO)
	Input.action_press("right")
	await frames(25)
	Input.action_press("crouch")
	await frames(2)
	await jump()
	check(player.air_move == &"LongJump" and player.velocity.x > 8, "salto longo")

	await reset_at(Vector3.ZERO)
	Input.action_press("right")
	await frames(25)
	Input.action_release("right")
	Input.action_press("left")
	await frames(2)
	await jump()
	check(player.air_move == &"SideFlip" and player.velocity.x < 0, "mortal lateral")

	await reset_at(Vector3(38.9, 2.4, 0))
	player.velocity.x = player.run_speed
	Input.action_press("right")
	for index in 20:
		if player.wall_time > 0:
			break
		await frames(1)
	await jump()
	check(player.air_move == &"WallKick" and player.velocity.x < 0, "salto de parede")

	await reset_at(Vector3(0, 1.8, 0))
	Input.action_press("dive")
	await frames(2)
	check(player.air_move == &"AirKick" and player.velocity.y > 0, "chute aéreo")

	await reset_at(Vector3.ZERO)
	Input.action_press("right")
	await frames(28)
	Input.action_press("dive")
	await frames(2)
	check(player.air_move == &"Dive", "mergulho de corrida")
	check(await wait_for_ground(), "pouso após mergulho")
	check(player.belly_slide, "deslizada após mergulho")
	await jump()
	check(player.air_move == &"Rollout", "cambalhota de saída")

	await reset_at(Vector3(0, 2.2, 0))
	Input.action_press("crouch")
	await frames(2)
	check(player.air_move == &"PoundWindup", "preparação do impacto vertical")
	check(await wait_for_ground(), "pouso após impacto vertical")
	check(impacts == 1 and Game.is_hit_stopped(), "impacto vertical emitido uma vez e pausa a física")
	check(player.impact_ring.ring.visible and player.impact_ring.chips.emitting,
		"impacto vertical inicia anel e fragmentos")
	while Game.is_hit_stopped():
		await frames(1)
	check(is_equal_approx(Engine.time_scale, 1.0), "impacto vertical restaura o tempo")

	var floating_platform := add_block(Vector3(-17, 1.2, 0), Vector3(2, .25, 2))
	for direction in [1.0, -1.0]:
		await reset_at(Vector3(floating_platform.position.x - 1.65 * direction, .85, 0))
		player.velocity = Vector3(9.6 * direction, 6.5, 0)
		player.air_move = &"Jump"
		var action := "right" if direction > 0.0 else "left"
		Input.action_press(action)
		var hit_side := false
		var maintained_direction := true
		for frame in 40:
			await frames(1)
			hit_side = hit_side or player.is_on_wall()
			maintained_direction = maintained_direction and player.velocity.x * direction >= -.01 and player.air_move != &"Bonk"
		check(hit_side and maintained_direction and (player.position.x - floating_platform.position.x) * direction > 0,
			"salto rápido bate na quina e segue para %s ao passar acima dela" % action)
	floating_platform.queue_free()

	var ledge := add_block(Vector3(22, .66, 0), Vector3(2, 1.32, 2))
	await reset_at(Vector3(20.46, .75, 0))
	Input.action_press("right")
	player.velocity.x = player.run_speed
	for index in 15:
		if player.ledge == ledge:
			break
		await frames(1)
	check(player.ledge == ledge, "agarra borda enquanto desce")
	check(visual.pose_name == &"LedgeHang" and absf(visual.position.y) > .01,
		"pose de borda começa no quadro da captura sem salto visual")
	var hanging_position := player.global_position
	await frames(10)
	check(player.global_position.is_equal_approx(hanging_position) and absf(visual.position.y) < .01,
		"visual converge suavemente para a borda com colisão ancorada")
	var visual_before_climb: Vector3 = visual.global_position
	await jump()
	check(player.ledge == null and player.position.y > 1.3, "sobe da borda com salto")
	check(visual.pose_name == &"LedgeClimb" and visual.global_position.distance_to(visual_before_climb) < .12,
		"salto do topo começa a puxada sem transportar o modelo num quadro")
	Input.action_release("jump")
	Input.action_release("right")
	await frames(18)
	check(visual.pose_name != &"LedgeClimb" and visual.position.length() < .01,
		"puxada termina com o modelo alinhado à colisão")

	await reset_at(Vector3(23.54, .75, 0))
	Input.action_press("left")
	player.velocity.x = -player.run_speed
	var saw_auto_climb := false
	var smooth_auto_climb := true
	for index in 44:
		var previous: Vector3 = visual.global_position
		await frames(1)
		if visual.pose_name == &"LedgeClimb":
			saw_auto_climb = true
			smooth_auto_climb = smooth_auto_climb and visual.global_position.distance_to(previous) < .20
	check(saw_auto_climb and smooth_auto_climb, "direcional mantido sobe suavemente pelo outro lado")

	await check_items()
	await check_roll()
	await check_inputs_after_hit_stop()
	await check_single_jump_gap()
	await check_crate_landings()
	await check_grounded_poses()
	add_block(Vector3(10, .12, 0), Vector3(1.3, .24, 2))
	await reset_at(Vector3(8.5, 0, 0))
	Input.action_press("right")
	await frames(29)
	check(player.position.x > 9.35 and player.position.y > .22, "sobe degrau baixo sem salto")
	await reset_at(Vector3(8.5, 0, 0))
	Input.action_press("crouch")
	await frames(3)
	Input.action_press("right")
	await frames(40)
	check(player.position.x > 9.35 and player.position.y > .22 and player.crouched,
		"degrau também é transitável andando agachado")

	var objects := preload("res://environment/movement/MovementObjects.tscn").instantiate() as Node3D
	add_child(objects)
	await reset_at(Vector3(-4.2, 2.4, 0))
	Input.action_press("crouch")
	await frames(110)
	check(not objects.has_node("Crate"), "impacto quebra a caixa")

	await reset_at(Vector3(-5.95, 1.3, 0))
	for index in 45:
		if player.air_move == &"Bounce":
			break
		await frames(1)
	check(player.air_move == &"Bounce" and player.velocity.y > 8, "trampolim dispara no contato descendente")

	await reset_at(Vector3(-4.95, 0.0, 0))
	Input.action_press("climb")
	await frames(94)
	check(player.pole == objects.get_node("Pole") and player.position.y > 2.7, "poste permite subir até perto do topo")
	var falling := objects.get_node("FallingPlatform") as Node3D
	var resting_position := falling.position
	Input.action_press("left")
	await jump()
	check(player.air_move == &"PoleJump" and player.pole == null, "salto de saída do poste")
	await frames(6)
	Input.action_release("left")
	Input.action_release("climb")
	for frame in 90:
		if player.is_on_floor():
			break
		await frames(1)
	check(absf(player.position.y - resting_position.y) < .2, "salto pousa na plataforma que cai")
	await frames(70)
	check(falling.position.y < 2.6, "plataforma cai após contato")
	await reset_at(Vector3.ZERO)
	await frames(170)
	check(falling.position.is_equal_approx(resting_position), "plataforma volta após a queda")

	var wind := objects.get_node("Wind") as Area3D
	await reset_at(wind.global_position)
	check(player.wind_at_player() > 0.0, "vento de cena inserida em execução entra na lista")
	player.wind_feather_time = 1.0
	Input.action_press("jump")
	await frames(2)
	player.velocity.y = -5.0
	await frames(1)
	check(is_equal_approx(player.velocity.y, -1.15), "corrente de vento dá sustentação extra à Pluma")
	Input.action_release("jump")
	wind.queue_free()
	await frames(2)
	check(is_zero_approx(player.wind_at_player()), "zona removida deixa de aplicar vento")

	Audio.stop_all()
	await get_tree().create_timer(.3).timeout
	check_strike_skeleton()
	await check_board_bounce()
	await reset_at(Vector3(0, 3, 0))
	var first_stomp: int = player.stomp_enemy(false)
	var second_stomp: int = player.stomp_enemy(false)
	check(first_stomp == 1 and second_stomp == 2, "pisões no ar aumentam a recompensa")
	Game.cancel_hit_stop()
	check(await wait_for_ground(), "personagem pousa depois do combo")
	await frames(2)
	check(player.stomp_chain == 0, "pousar encerra a sequência de pisões")
	get_tree().quit(failures)

func check_board_bounce() -> void:
	var burst := preload("res://environment/effects/WoodBurst.tscn").instantiate()
	burst.position = Vector3(30, .18, .24)
	add_child(burst)
	var saw_bounce := false
	for frame in 34:
		await frames(1)
		if not is_instance_valid(burst):
			break
		for index in burst.active_boards:
			if burst.bounced[index] == 1 and burst.velocities[index].y > 0.0:
				saw_bounce = true
	check(saw_bounce, "tábuas da caixa quicam no piso")

func check_strike_skeleton() -> void:
	var visual := player.get_node("Visual")
	var rig: Skeleton3D = visual.rig
	var hips: int = visual.joint("Hips")
	var support: int = visual.joint("LeftFoot")
	var stable := true
	var fist_travel := 0.0
	var kick_travel := 0.0
	for stage in 4:
		var pose: StringName = [&"Punch", &"Punch", &"Kick", &"AirKick"][stage]
		var tip: int = visual.joint(["LeftHand", "RightHand", "RightFoot", "RightFoot"][stage])
		for frame in 48:
			visual.update_pose(pose, 1, 0, 1.0 / 60, 0, 0, 0, stage, frame / 60.0)
			if frame < 9:
				continue
			var reach := rig.get_bone_global_pose(tip).origin.z - rig.get_bone_global_rest(tip).origin.z
			if stage < 2:
				fist_travel = maxf(fist_travel, reach)
			else:
				kick_travel = maxf(kick_travel, reach)
			stable = stable and rig.get_bone_pose_position(hips).distance_to(rig.get_bone_rest(hips).origin) < .001
			stable = stable and rig.get_bone_global_pose(support).origin.distance_to(rig.get_bone_global_rest(support).origin) < .001
			if frame == 47:
				stable = stable and absf(reach) < .01
	check(stable and fist_travel > .12 and kick_travel > .15, "golpes estendem e recolhem o membro com quadril e pé de apoio estáveis")
