extends Node

const Calm = preload("res://tests/calm.gd")
## Percorre com entradas reais os trechos novos do Ocaso e vence o Guardião.

const AirMotion = preload("res://player/states/air_motion.gd")

@onready var world: Node3D = $World
@onready var player: CharacterBody3D = $World/Player
@onready var path := $World/DuskPath
var failures := 0
var deaths := 0
var damage := 0

func check(condition: bool, label: String) -> bool:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
	return condition

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func release() -> void:
	for action in [&"left", &"right", &"jump", &"climb", &"crouch", &"roll"]:
		Input.action_release(action)

func tap(action: StringName, hold := 2) -> void:
	Input.action_press(action)
	await frames(hold)
	Input.action_release(action)

func steer(x: float) -> void:
	Input.action_release("left")
	Input.action_release("right")
	var gap := x - player.position.x
	var stopping := player.velocity.x * absf(player.velocity.x) / 44.0
	if absf(gap) > .12 and signf(gap - stopping) == signf(gap):
		Input.action_press("right" if gap > 0 else "left")

func run_to(x: float, limit := 300) -> bool:
	for frame in limit:
		steer(x)
		await frames(1)
		if absf(player.position.x - x) < .25:
			release()
			return true
	release()
	return false

## Jumps toward a landing; the second jump comes near the top of the first one.
func leap(x: float, y: float, double := false) -> bool:
	Input.action_press("jump")
	var left_floor := false
	for frame in 150:
		steer(x)
		if double and frame == 20:
			Input.action_release("jump")
		if double and frame == 22:
			Input.action_press("jump")
		await frames(1)
		left_floor = left_floor or not player.is_on_floor()
		if left_floor and player.is_on_floor():
			break
	release()
	await frames(4)
	return check(player.is_on_floor() and absf(player.position.y - y) < .45 and absf(player.position.x - x) < 1.2,
		"salto alcança %.1f, chegada %.1f × %.1f" % [x, player.position.x, player.position.y])

func place(point: Vector3) -> void:
	release()
	player.reset_moves()
	player.position = point
	player.velocity = Vector3.ZERO
	player.stun = 0.0
	Game.health = 3
	await frames(8)

func _ready() -> void:
	Calm.enemies(get_tree())
	process_mode = PROCESS_MODE_ALWAYS
	world.process_mode = PROCESS_MODE_PAUSABLE
	player.get_node("State").entered.connect(func(state: StringName) -> void:
		if state == &"Death": deaths += 1)
	await frames(5)
	await test_lanterns()
	await test_switch()
	await test_climb()
	await test_avalanche()
	await test_cannons()
	check(await run_to(188.9), "antecâmara leva ao último checkpoint")
	await test_guardian(world.get_node("Guardian"), "Guardião do Ocaso")
	check(Powers.unlocked.is_empty(), "Ocaso é vencido sem nenhum poder")
	await test_garden_guardian()
	get_tree().paused = false
	Audio.stop_all()
	get_tree().quit(failures)

func test_lanterns() -> void:
	await place(Vector3(51.6, 2.84, 0))
	check(await run_to(54.0), "chega à fila de lanternas")
	await frames(4)
	var coins: int = Game.counts[1]
	for hit in 3:
		await tap(&"jump", 20)
		await frames(40)
	check(Game.counts[1] == coins + 3, "cabeçadas tiram uma moeda por vez da lanterna")
	Input.action_press("right")
	await frames(6)
	coins = Game.counts[1]
	await tap(&"roll")
	await frames(95)
	Input.action_release("right")
	check(Game.counts[1] == coins + 6 and Game.health == 3, "rolo em sequência rende 1, 2 e 3 moedas")

func test_switch() -> void:
	await place(Vector3(65.0, 2.84, 0))
	var step := path.get_node("SunPath/Step") as StaticBody3D
	check(not step.is_visible_in_tree() and step.get_node("Collision").disabled, "caminho do sol começa oculto")
	await run_to(68.0)
	check(step.is_visible_in_tree() and not step.get_node("Collision").disabled, "Botão do Sol revela o caminho")
	for point in [Vector2(71.2, 3.3), Vector2(74.0, 4.1), Vector2(76.8, 3.9), Vector2(79.6, 3.4), Vector2(82.4, 3.2)]:
		if not await leap(point.x, point.y, point.x < 72.0):
			break
	check(path.get_node("SunSwitch").remaining > 1.0, "travessia sobra tempo no Botão do Sol")
	for frame in 420:
		if path.get_node("SunSwitch").remaining <= 0.0:
			break
		await frames(1)
	await frames(2)
	check(step.get_node("Collision").disabled, "caminho some quando o tempo acaba")

func test_climb() -> void:
	await place(Vector3(87.4, 3.22, 0))
	Input.action_press("right")
	for frame in 60:
		await frames(1)
		if player.velocity.y > 9.0:
			break
	check(player.velocity.y > 9.0, "flor-mola lança ao caminhar sobre ela")
	for frame in 90:
		steer(91.9)
		await frames(1)
		if player.is_on_floor():
			break
	release()
	check(absf(player.position.y - 6.6) < .3, "flor-mola alcança a primeira saliência")
	var lift := path.get_node("ClimbLift") as Node3D
	await run_to(92.6)
	for frame in 300:
		if lift.position.y < 7.5:
			break
		await frames(1)
	await leap(95.5, lift.position.y, true)
	for frame in 300:
		if lift.position.y > 8.7:
			break
		await frames(1)
	await leap(98.6, 9.4, true)
	await leap(101.6, 9.9)
	await leap(104.0, 10.3)
	await leap(106.6, 10.6)

func test_avalanche() -> void:
	var boulder := path.get_node("Avalanche")
	await place(Vector3(107.2, 10.62, 0))
	check(Game.checkpoint.x > 107.0 and not boulder.running, "checkpoint antes da avalanche")
	Input.action_press("right")
	await frames(60)
	check(boulder.running, "avalanche começa quando o coelho avança")
	Input.action_release("right")
	for frame in 400:
		await frames(1)
		if Game.health < 3:
			break
	check(Game.health == 2, "ficar parado custa um coração")
	player.position.y = -9.0
	await frames(45)
	check(not boulder.running and boulder.position.x < 105.0, "avalanche volta ao início depois da queda")
	Game.health = 3
	player.health.shield = 0.0
	var falls := deaths
	var closest := 99.0
	# A simple runner: roll at crawlers and crates, jump at gaps.
	Input.action_press("right")
	for frame in 1500:
		var x := player.position.x
		closest = minf(closest, x - boulder.position.x if boulder.running else 99.0)
		var at_gap := false
		for edge in [123.5, 135.5, 146.5]:
			at_gap = at_gap or (x > edge - .35 and x < edge + .5)
		if at_gap and player.is_on_floor():
			Input.action_press("jump")
		elif player.velocity.y < 0.0:
			Input.action_release("jump")
		var target_ahead := false
		for enemy in get_tree().get_nodes_in_group("crawler"):
			var ahead: float = enemy.global_position.x - x
			target_ahead = target_ahead or (not enemy.defeated and ahead > .2 and ahead < 1.9)
		for crate in get_tree().get_nodes_in_group("surprise_crate"):
			var ahead: float = crate.global_position.x - x
			target_ahead = target_ahead or (not crate.broken and ahead > .2 and ahead < 1.9)
		if x > 126.9 and x < 128.0:
			target_ahead = true
		if target_ahead and player.is_on_floor() and not at_gap and frame % 4 < 2:
			Input.action_press("roll")
		else:
			Input.action_release("roll")
		await frames(1)
		if x > 150.6 or deaths > falls:
			break
	release()
	check(player.position.x > 150.0 and deaths == falls, "corrida contra a avalanche termina na ilha segura em x %.1f" % player.position.x)
	print("INFO avalanche: menor distância %.1f, vida %d" % [closest, Game.health])
	check(closest < 8.0, "avalanche mantém a pressão")
	await frames(90)

func test_cannons() -> void:
	await place(Vector3(152.0, 6.62, 0))
	await run_to(154.8)
	await frames(10)
	check(player.cannon == path.get_node("FirstCannon"), "primeiro canhão captura e espera o botão")
	await frames(60)
	check(is_instance_valid(player.cannon), "primeiro canhão não dispara sozinho")
	await tap(&"jump")
	var ridden := {}
	for frame in 420:
		await frames(1)
		if is_instance_valid(player.cannon):
			ridden[player.cannon.name] = true
		if player.is_on_floor() and player.position.x > 170.0:
			break
	check(ridden.has(&"SecondCannon") and ridden.has(&"ThirdCannon"), "canhões em sequência se encadeiam")
	check(player.is_on_floor() and player.position.x > 178.8, "constelação termina na antecâmara em x %.1f" % player.position.x)

func test_garden_guardian() -> void:
	get_tree().paused = false
	world.queue_free()
	await frames(3)
	world = preload("res://worlds/world_01/level_01/World_01_Level_01.tscn").instantiate()
	world.process_mode = PROCESS_MODE_PAUSABLE
	add_child(world)
	player = world.get_node("Player")
	damage = 0
	await frames(5)
	await place(Vector3(212.4, 3.92, 0))
	await test_guardian(world.get_node("Expansion/LookoutTrail/Guardian"), "Guardião dos Jardins")

func test_guardian(boss: Area3D, label: String) -> void:
	var boss_parent := boss.get_parent()
	Game.health = 3
	var fight := 0
	Input.action_press("right")
	var last_health: int = Game.health
	var stomps := 0
	var known: int = boss.health
	# The fighter only sees what a player sees: position, colour cue and ground marks.
	for frame in 60 * 150:
		fight = frame
		if not is_instance_valid(boss) or boss.defeated:
			break
		if Game.health < last_health:
			damage += 1
		last_health = Game.health
		if boss.health < known:
			stomps += 1
		known = boss.health
		fight_step(boss)
		await frames(1)
	release()
	var won: bool = not is_instance_valid(boss) or boss.defeated
	check(won, label + " é vencido com comandos normais")
	print(label + " INFO chefe: %.1f s, %d danos, %d mortes" % [fight / 60.0, damage, deaths])
	check(fight > 60 * 9, "luta dura mais do que alguns golpes seguidos")
	await frames(100)
	var goal := boss_parent.get_node_or_null("GuardianCrystal") as Area3D
	if check(goal != null, "Guardião entrega a meta"):
		for attempt in 4:
			if Game.complete:
				break
			await run_to(goal.global_position.x, 200)
			await tap(&"jump", 16)
			await frames(40)
	check(Game.complete, "tocar a meta conclui a fase: " + label)

func fight_step(boss: Area3D) -> void:
	var offset := player.position.x - boss.position.x
	if not boss.active:
		steer(boss.origin.x)
		return
	if player.is_on_floor() and not Input.is_action_pressed("jump"):
		Input.action_release("crouch")
	var goal := player.position.x
	var danger := false
	for helper in boss.helpers:
		if is_instance_valid(helper) and helper.has_node("Shard") and absf(helper.position.x - player.position.x) < 1.0:
			goal = player.position.x + (1.6 if helper.position.x < player.position.x else -1.6)
			danger = true
	var wants_jump := false
	var opening: bool = boss.charge_recovery if boss.stomp_after_charge else boss.action in [boss.Action.RECOVER, boss.Action.WINDUP]
	if opening and boss.action != boss.Action.FURY and not danger:
		goal = boss.position.x
		wants_jump = absf(offset) < 2.3
	elif not danger:
		var side := signf(offset) if not is_zero_approx(offset) else 1.0
		goal = boss.origin.x + side * 5.4
		if boss.action == boss.Action.ATTACK and boss.attack == boss.Attack.CHARGE:
			wants_jump = absf(offset) < 2.7
			if not player.is_on_floor():
				goal = boss.origin.x - side * 5.4
		if boss.waves.visible:
			var reach := absf(boss.right_wave.position.x * boss.scale.x)
			wants_jump = wants_jump or (absf(offset) - reach < 1.7 and absf(offset) > reach - .2)
		if boss.attack == boss.Attack.JUMP and boss.action == boss.Action.ATTACK and absf(offset) < 2.2:
			goal = player.position.x + side * 2.0
	steer(clampf(goal, boss.origin.x - (6.2 if boss.stomp_after_charge else 4.7), boss.origin.x + 4.9))
	if wants_jump and player.is_on_floor():
		Input.action_press("jump")
	elif player.velocity.y <= 0.0:
		Input.action_release("jump")
