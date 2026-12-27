extends Node

const Calm = preload("res://tests/calm.gd")
const AirMotion = preload("res://player/states/air_motion.gd")

const World = preload("res://worlds/world_01/level_01/World_01_Level_01.tscn")
@onready var world := $World
@onready var player := $World/Player as CharacterBody3D
@onready var expansion := $World/Expansion
var failures := 0

func frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame

func check(condition: bool, label: String) -> bool:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1
	return condition

func stop_input() -> void:
	for action in [&"left", &"right", &"jump", &"climb", &"crouch", &"roll"]:
		Input.action_release(action)

func steer(target_x: float) -> void:
	var remaining := target_x - player.position.x
	var braking: float = player.braking * (1.0 if player.is_on_floor() else player.air_control)
	var braking_distance := player.velocity.x * absf(player.velocity.x) / (2.0 * braking)
	var side := signf(remaining)
	var still_approaching := signf(braking_distance) == side and absf(remaining) > absf(braking_distance)
	Input.action_release("left")
	Input.action_release("right")
	if absf(remaining) > 0.12 and (still_approaching or absf(player.velocity.x) < 0.25):
		Input.action_press("right" if side > 0 else "left")

func jump_to(target: Node3D, double_jump := false, delay := 0, runup := 0) -> bool:
	var left_floor := false
	var second_jump_frame := 19
	var start_x := player.position.x
	if runup > 0:
		steer(target.global_position.x)
		await frames(runup)
	Input.action_press("jump")
	for frame in 130:
		var goal := target.global_position
		if frame >= delay:
			steer(goal.x)
		if double_jump and frame == second_jump_frame - 2:
			Input.action_release("jump")
		if double_jump and frame == second_jump_frame:
			Input.action_press("jump")
		await frames(1)
		left_floor = left_floor or not player.is_on_floor()
		if left_floor and player.is_on_floor() and absf(player.position.x - goal.x) < 0.55 and absf(player.position.y - goal.y) < 0.2:
			stop_input()
			await frames(9)
			return check(true, str(target.name))
		if player.get("recovery") > 0:
			break
	stop_input()
	return check(false, "%s de %.2f com chegada %s" % [target.name, start_x, player.position])

func run_to(x: float, limit: int) -> bool:
	for i in limit:
		steer(x)
		await frames(1)
		if absf(player.position.x - x) < .24 or Game.complete:
			stop_input()
			return true
	stop_input()
	return false

func stomp(crate: Node3D) -> bool:
	var target_x := crate.global_position.x
	var meadow := crate.get_parent()
	await frames(2)
	Input.action_press("jump")
	for frame in 75:
		steer(target_x)
		await frames(1)
		if not is_instance_valid(crate):
			stop_input()
			var bounced := player.velocity.y > 0
			var burst := meadow.get_node_or_null("WoodBurst")
			var splinters := burst.get_node("Splinters") as CPUParticles3D if burst else null
			var scattered := is_instance_valid(splinters) and splinters.mesh != null and splinters.emitting
			await frames(50)
			return bounced and scattered and not is_instance_valid(burst)
	stop_input()
	return false

func stomp_patrol(patrol: Area3D) -> bool:
	await frames(2)
	Input.action_press("jump")
	for frame in 75:
		steer(patrol.global_position.x)
		await frames(1)
		if patrol.get("defeated"):
			stop_input()
			await frames(50)
			return true
	stop_input()
	return false

func test_meadow() -> void:
	var meadow := expansion.get_node("FlowerMeadow")
	check(await run_to(71.9, 450) and player.is_on_floor() and not Game.complete, "continua pelo templo até o prado")
	var first := meadow.get_node("EntryCrate") as StaticBody3D
	var coins: int = Game.counts[1]
	check(not await run_to(first.position.x, 42) and is_instance_valid(first), "impacto lateral conserva a caixa")
	await run_to(71.95, 55)
	check(await stomp(first) and Game.counts[1] == coins + 1, "aterrissagem anima a caixa, lança estilhaços e libera uma moeda")

	check(await run_to(79.95, 150) and player.position.y > 2.7, "primeira subida gramada a pé")
	var gold: int = Game.counts[0]
	check(await stomp(meadow.get_node("FirstTerraceCrate")) and Game.counts[0] == gold + 1, "caixa do primeiro terraço libera cristal")
	var sentry := meadow.get_node("TerraceSentry") as Area3D
	check(await stomp_patrol(sentry), "sentinela do terraço pode ser derrotada por cima")
	var heart_guard := meadow.get_node("HeartGuardLeft") as Area3D
	check(await run_to(84.15, 150) and player.position.y > 3.0, "segunda subida gramada a pé")
	var guard_x: float = heart_guard.position.x
	var moved := false
	for frame in 24:
		await frames(1)
		moved = moved or absf(heart_guard.position.x - guard_x) > .06
	check(moved and meadow.has_node("HeartGuardRight"), "dois inimigos cercam a caixa do coração")
	check(await stomp_patrol(heart_guard), "salto abre espaço para a caixa escoltada")
	await run_to(85.9, 100)
	Game.health = 2
	check(await stomp(meadow.get_node("SecondTerraceCrate")) and Game.health == 3, "caixa do segundo terraço libera coração")
	var shelf_entry := Marker3D.new()
	shelf_entry.name = "Prateleira de flores"
	meadow.add_child(shelf_entry)
	shelf_entry.position = Vector3(88.85, 5.15, 0)
	await jump_to(shelf_entry, true, 14)
	check(await stomp(meadow.get_node("ShelfCrate")), "caixa da saliência opcional pode ser quebrada")
	check(await run_to(96.05, 185) and Game.checkpoint.x > 96.0, "checkpoint do prado após os terraços")
	var hud := world.get_node("CanvasLayer")
	check(hud.notice.is_visible_in_tree(), "HUD anuncia o checkpoint do prado")
	player.position.y = -9
	await frames(45)
	check(absf(player.position.x - Game.checkpoint.x) < 0.12 and not meadow.has_node("EntryCrate"), "respawn do prado mantém as caixas já abertas")
	check(await run_to(101.1, 130) and not Game.complete and player.position.y > 2.6, "mirante dá acesso à trilha final")

	var camera := world.get_node("CameraRig") as Camera3D
	check(camera.position.x > 98.0, "câmera acompanha o mirante")

	var lookout_time := Game.run_time
	await test_new_sections()
	await test_final_trail(hud, lookout_time)

func jump_toward(x: float, y: float, double_jump := false, runup := 0) -> bool:
	var marker := Marker3D.new()
	marker.name = "Pouso_%s" % x
	world.add_child(marker)
	await frames(1)
	marker.global_position = Vector3(x, y, 0)
	var landed := await jump_to(marker, double_jump, 0, runup)
	marker.queue_free()
	return landed

func ground_pound_enemy(enemy: Area3D) -> bool:
	await frames(3)
	Input.action_press("jump")
	for frame in 85:
		steer(enemy.global_position.x)
		if (frame >= 12 and player.air_move in [AirMotion.Move.JUMP, AirMotion.Move.DOUBLE_JUMP] and not player.is_on_floor()
			and absf(player.position.x - enemy.global_position.x) < .48):
			Input.action_press("crouch")
		await frames(1)
		if enemy.defeated:
			stop_input()
			await frames(14)
			return true
	stop_input()
	return false

func check_features(section: Node, names: Array[String]) -> void:
	for feature in names:
		check(section.has_node(feature), "%s inclui %s" % [section.name, feature])

func checkpoint_is_current(beacon: Area3D) -> bool:
	return beacon.activated and Game.checkpoint.is_equal_approx(beacon.global_position + beacon.respawn_offset)

func test_new_sections() -> void:
	var walk := expansion.get_node("WindWalk")
	var ruins := expansion.get_node("CascadeRuins")
	var corridor := expansion.get_node("SpikeCorridor")
	check_features(walk, ["PracticeLift", "GustFerry", "IntroGust", "FerryGust", "ShelfFlyer", "FerryFlyer", "WindTreasure"])
	check_features(ruins, ["ClimbPole", "WestWall", "EastWall", "FallingStep", "WaterfallMain", "CascadeCheckpoint", "RecoveryHeart", "CascadeTreasure"])
	check_features(corridor, ["PracticeSpiked", "CorridorSpiked", "SurpriseCrate", "HighCache", "CorridorCheckpoint", "CorridorTreasure"])
	check(await run_to(103.4, 95) and player.is_on_floor(), "mirante liga ao Caminho dos Ventos")
	await frames(2)
	await jump_to(walk.get_node("PracticeLift"))
	await jump_to(walk.get_node("WindStep"), false, 0, 14)
	check(await run_to(111.02, 60), "aproximação segura da primeira rajada")
	await jump_toward(113.1, 3.45)
	check(await run_to(115.08, 100), "alcança a plataforma da rajada")
	await frames(2)
	var ferry := walk.get_node("GustFerry")
	var ferry_crystal := ferry.get_node("GuideCrystal4") as Area3D
	for frame in 400:
		steer(114.5)
		if ferry.position.x < 117.8 and absf(player.position.x - 114.5) < .3:
			break
		await frames(1)
	await jump_to(ferry, true, 0, 10)
	for frame in 30:
		if not is_instance_valid(ferry_crystal) or ferry_crystal.taken:
			break
		steer(ferry_crystal.global_position.x)
		await frames(1)
	stop_input()
	check(not is_instance_valid(ferry_crystal) or ferry_crystal.taken, "cristal acompanha a balsa e é coletado no pouso")
	await jump_to(walk.get_node("WindRest"), true)
	var wind_checkpoint := walk.get_node("WindCheckpoint") as Area3D
	check(checkpoint_is_current(wind_checkpoint), "pouso no Caminho dos Ventos ativa o checkpoint")
	player.position.y = -9.0
	await frames(42)
	check(player.is_on_floor() and player.global_position.distance_to(Game.checkpoint) < .12,
		"queda devolve o jogador ao checkpoint do Caminho dos Ventos")
	await jump_to(walk.get_node("CloudNook"), true, 34)
	check(Save.data.get_value(Game.level.treasure_section, "windwalk_cloud", false), "tesouro dos ventos acessível")
	await jump_to(walk.get_node("WindRest"))

	check(await run_to(127.15, 100) and player.is_on_floor(), "chegada ao poste das cascatas")
	Input.action_press("climb")
	await frames(83)
	check(player.pole == ruins.get_node("ClimbPole") and player.position.y > 5.6, "poste permite subir acima da primeira borda")
	Input.action_release("climb")
	Input.action_press("right")
	await jump_to(ruins.get_node("PoleLanding"))
	await jump_to(ruins.get_node("WallStep"))
	await jump_toward(133.1, 7.55)
	await jump_to(ruins.get_node("FallsApproach"))
	await jump_to(ruins.get_node("FallingStep"))
	check(ruins.get_node("FallingStep").timer >= 0, "plataforma das cascatas cede depois do pouso")
	await jump_toward(140.92, 8.9)
	check(await run_to(142.0, 90) and checkpoint_is_current(ruins.get_node("CascadeCheckpoint")), "checkpoint intermediário da cascata ativado")
	Game.health = 2
	check(await run_to(144.55, 90) and Game.health == 3, "coração da cascata recupera vida")
	await frames(12)
	await jump_to(ruins.get_node("CascadeAlcove"), true, 15)
	check(Save.data.get_value(Game.level.treasure_section, "cascade_alcove", false), "tesouro da cascata acessível")
	await jump_toward(149.7, 7.45)
	var reached_corridor := await run_to(157.25, 170)
	await frames(8)
	check(reached_corridor and player.is_on_floor(), "descida das cascatas conecta ao corredor")
	check(await ground_pound_enemy(corridor.get_node("PracticeSpiked")), "impacto vertical derrota os espinhos isolados")
	await jump_toward(161.65, 4.85)
	check(await run_to(162.55, 100), "rota principal dá acesso à rota alta")
	await frames(12)
	await jump_to(corridor.get_node("HighStep"), true, 12)
	await jump_to(corridor.get_node("HighRun"))
	await jump_to(corridor.get_node("HighCache"), false, 0, 18)
	check(Save.data.get_value(Game.level.treasure_section, "corridor_high", false), "rota alta rende o tesouro único")
	await jump_toward(176.45, 3.45)
	check(await run_to(176.65, 90) and checkpoint_is_current(corridor.get_node("CorridorCheckpoint")), "checkpoint depois dos espinhos ativado")
	# Leave enough runway for an unshortened jump over the crate.
	check(await run_to(177.55, 90) and await stomp(corridor.get_node("SurpriseCrate")),
		"caixa do corredor libera a passagem e entrega o prêmio")
	check(player.health.crystal_guard, "caixa do corredor entrega a Casca de Cristal")
	check(await run_to(187.95, 150) and player.is_on_floor(), "corredor se conecta à trilha final a pé")

func reach_cannon(trail: Node3D) -> bool:
	var cannon := trail.get_node("Cannon")
	var last_jump := -60
	for frame in 450:
		if player.cannon == cannon:
			stop_input()
			return true
		if player.recovery > 0.0:
			break
		steer(cannon.position.x)
		if frame == last_jump + 26:
			Input.action_release("jump")
		if player.is_on_floor() and frame > last_jump + 27:
			var jump_to_mouth := absf(cannon.position.x - player.position.x) < 1.1
			var barrel_ahead := false
			for child in trail.get_children():
				if child is RigidBody3D:
					var distance: float = child.global_position.x - player.global_position.x
					if distance > .4 and distance < 3.0:
						barrel_ahead = true
						break
			if jump_to_mouth or barrel_ahead:
				last_jump = frame
				Input.action_press("jump")
		await frames(1)
	stop_input()
	return false

func test_final_trail(hud: Node, lookout_time: float) -> void:
	var trail := expansion.get_node("LookoutTrail")
	check_features(trail, ["Spiked", "Flyer", "BarrelSpawner", "Cannon", "Vine", "VineAnchor", "TrailCheckpoint", "Guardian"])
	check(trail.find_children("*", "Label3D").is_empty(), "Mirante sem textos flutuantes")
	check(await run_to(188.7, 50), "entrada da trilha deslocada")
	check(await ground_pound_enemy(trail.get_node("Spiked")), "impacto vertical derrota os espinhos no Mirante")
	check(await reach_cannon(trail), "atravessa a rampa dos barris e alcança o canhão")
	if player.cannon:
		for frame in 230:
			if player.cannon.launch_velocity().x > 8.5 and player.cannon.launch_velocity().x < 10.4:
				break
			await frames(1)
	Input.action_press("right")
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	check(player.cannon == null and player.velocity.y > 0, "canhão lança pelo botão Pulo")
	check(await run_to(212.45, 160), "lançamento atravessa o vão")
	await frames(28)
	var final_checkpoint: Area3D = trail.get_node("TrailCheckpoint")
	check(checkpoint_is_current(final_checkpoint),
		"checkpoint anterior ao chefe ativado pela travessia")
	var trail_crystal := trail.get_node_or_null("TrailCrystal3")
	if trail_crystal and not trail_crystal.taken:
		await run_to(208.85, 95)
	check(not is_instance_valid(trail_crystal) or trail_crystal.taken, "cristal do Mirante é coletável na ilha de chegada")
	check(await run_to(215.0, 100), "chegada à arena final")
	print("INFO Do mirante à arena com os três tesouros: %.1f s de jogo" % (Game.run_time - lookout_time))
	var boss := trail.get_node("Guardian")
	check(boss.active and not Game.complete and not trail.has_node("GuardianCrystal"),
		"Guardião deslocado ativa a luta antes da conclusão")
	player.position.y = -9.0
	await frames(42)
	check(player.global_position.distance_to(Game.checkpoint) < .12 and not boss.active,
		"queda na arena devolve o jogador ao último checkpoint")
	check(await run_to(215.0, 100) and boss.active, "arena reativa após respawn")
	player.set_physics_process(false)
	for expected in [2, 1, 0]:
		player.air_move = AirMotion.Move.GROUND_POUND
		player.velocity.y = -6.0
		boss.contact_player(player)
		player.reset_moves()
		check(boss.health == expected, "Guardião da trilha perde um ponto de vida")
		if expected > 0:
			for frame in 220:
				if boss.action != boss.Action.FURY:
					break
				await frames(1)
			Game.cancel_hit_stop()
		else:
			await frames(66)
	var crystal := trail.get_node_or_null("GuardianCrystal") as Area3D
	player.set_physics_process(true)
	if crystal:
		check(await run_to(crystal.global_position.x, 140), "recompensa alcançável a partir da arena")
	check(Game.complete, "cristal do Guardião conclui a fase")
	var seconds := floori(Game.run_time)
	var displayed_time := "Tempo · %02d:%02d" % [seconds / 60, seconds % 60]
	check(Game.treasure_progress() == "8/9" and hud.status_view.treasure_label.text == "8/9",
		"HUD conta oito dos nove tesouros únicos da fase")
	check("Tesouros · 8/9" in hud.pause_menu.result.text and "Estrelas · ★★☆" in hud.pause_menu.result.text,
		"resultado mostra tesouros e uma estrela por terço coletado")
	check(Game.goal_bonus == 0, "meta ao nível do chão conclui sem bônus de altura")
	check("Cenouras · 0/3" in hud.pause_menu.result.text, "resultado mostra o progresso de cenouras")
	check(hud.pause_menu.result.is_visible_in_tree() and displayed_time in hud.pause_menu.result.text
		and ("Moedas · %d" % Game.counts[1]) in hud.pause_menu.result.text, "resultado exibe tempo e moedas da partida")
	var previous_split := 0.0
	for split_name in [&"BridgeCheckpoint", &"MeadowCheckpoint", &"WindCheckpoint",
			&"CascadeCheckpoint", &"CorridorCheckpoint", &"TrailCheckpoint", &"Conclusão"]:
		var split := float(Game.splits.get(split_name, -1.0))
		check(split > previous_split, "parcial registrada em ordem para %s" % split_name)
		previous_split = split
	check(is_equal_approx(previous_split, Game.run_time), "parcial final corresponde ao total")

func test_cascade_recovery() -> void:
	var ruins := expansion.get_node("CascadeRuins")
	var platform: Node3D = ruins.get_node("FallingStep")
	# Land on the platform and stay on it through its full fall and reset.
	player.position = platform.position + Vector3.UP * .7
	player.velocity = Vector3.ZERO
	await frames(245)
	check(player.is_on_floor() and absf(player.position.y - 6.6) < .18
		and ruins.get_node("FallingStep").timer < 0.0, "plataforma cai sobre a prateleira de recuperação e retorna")
	check(await run_to(139.04, 90), "prateleira dá acesso ao degrau depois que a plataforma retorna")
	await frames(3)
	await jump_to(ruins.get_node("RecoveryStep"))
	await jump_toward(140.92, 8.9)
	check(await run_to(142.0, 90) and checkpoint_is_current(ruins.get_node("CascadeCheckpoint")),
		"rota de recuperação alcança o checkpoint das cascatas")

func test_optional_feather() -> void:
	var walk := expansion.get_node("WindWalk")
	player.reset_moves()
	player.position = Vector3(108.55, 3.16, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	check(await jump_to(walk.get_node("FeatherShelf"), true, 42),
		"rota opcional leva à prateleira da Pluma")
	var crate := walk.get_node_or_null("FeatherCrate") as StaticBody3D
	if is_instance_valid(crate):
		check(await run_to(109.45, 65), "alcança a lateral da caixa com espaço para rolar")
		await frames(8)
		player.facing = 1.0
		Input.action_press("right")
		Input.action_press("roll")
		await frames(2)
		Input.action_release("roll")
		Input.action_release("right")
		await frames(20)
		check(not is_instance_valid(crate), "rolo quebra a caixa da Pluma")
		if not is_instance_valid(crate):
			await run_to(110.55, 60)
		await frames(12)
	check(player.wind_feather_time > 0.0, "caixa opcional entrega a Pluma de Vento")
	var hud := world.get_node("CanvasLayer")
	check(hud.status_view.feather_icon.is_visible_in_tree() and hud.status_view.feather_timer.text.ends_with(" s"),
		"HUD exibe o ícone e o tempo restante da Pluma")

func test_cascade_glide_route() -> void:
	var ruins := expansion.get_node("CascadeRuins")
	var treasure := ruins.get_node("CascadeTreasure") as Area3D
	player.reset_moves()
	player.position = Vector3(142.05, 12.55, 0)
	player.velocity = Vector3.ZERO
	await frames(12)
	check(is_zero_approx(player.wind_at_player()) and player.wind_at_player(true) > 0,
		"corrente da rota não interfere com a cenoura na reserva")
	Powers.grant(&"orelhas")
	Input.action_press("right")
	await frames(13)
	Input.action_press("jump")
	var rode_gust := false
	for frame in 110:
		steer(146.65)
		await frames(1)
		rode_gust = rode_gust or (player.gliding and player.wind_at_player(true) > 0.0)
		if not is_instance_valid(treasure) or treasure.taken:
			break
	stop_input()
	check(rode_gust and Save.data.get_value("JardinsTesouros", "cascade_alcove", false),
		"planar pela corrente turquesa alcança o tesouro existente")

func test_level_carrots() -> void:
	player.wind_feather_time = 0.0
	stop_input()
	player.reset_moves()
	player.position = Vector3(88.8, 5.15, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	await run_to(89.35, 45)
	await frames(18)
	check(Powers.has(&"ima_cristal"), "prateleira do Prado concede Ímã de Cristal")

	var ruins := expansion.get_node("CascadeRuins")
	player.reset_moves()
	player.position = Vector3(142.60, 8.9, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	check(await jump_to(ruins.get_node("CarrotLedge"), true, 32),
		"salto duplo básico alcança a prateleira nova das Cascatas")
	await run_to(141.1, 45)
	await frames(18)
	check(Powers.has(&"orelhas"), "prateleira das Cascatas concede Orelhas Planadoras")

	player.reset_moves()
	player.position = Vector3(172.0, 7.9, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	await run_to(173.02, 45)
	await frames(18)
	check(Powers.has(&"salto_dourado") and Powers.carrot_progress() == "3/3",
		"rota alta do Corredor concede Salto Dourado e completa 3/3")
	var hud := world.get_node("CanvasLayer")
	check(hud.status_view.power_icons.get_child_count() == 3 and "Salto Dourado" in hud.pause_menu.power_menu.text,
		"HUD e pausa exibem os poderes conquistados")
	player.position.y = -9.0
	await frames(42)
	for section in ["FlowerMeadow", "CascadeRuins", "SpikeCorridor"]:
		check(not expansion.get_node(section).has_node("GoldenCarrot"), "cenoura não reaparece no respawn em " + section)

func check_powered_crossing(label: String, start: Vector3, exit_x: float) -> void:
	stop_input()
	player.reset_moves()
	player.position = start
	player.velocity = Vector3.ZERO
	player.stun = 0.0
	await frames(8)
	Input.action_press("right")
	await frames(15)
	Input.action_press("jump")
	await frames(3)
	var peak_x := player.position.x
	var extra_jumps := 0
	var used_golden := false
	var used_glide := false
	for frame in 360:
		peak_x = maxf(peak_x, player.position.x)
		used_golden = used_golden or player.air_move == AirMotion.Move.GOLDEN_JUMP
		used_glide = used_glide or player.gliding
		if player.is_on_floor() or player.recovery > 0.0:
			break
		if player.velocity.y <= .35 and extra_jumps < 2:
			Input.action_release("jump")
			await frames(2)
			Input.action_press("jump")
			await frames(3)
			extra_jumps += 1
		await frames(1)
	stop_input()
	check(used_golden and used_glide, "teste usa Salto Dourado e Orelhas em " + label)
	check(peak_x < exit_x, "%s exige pouso intermediário com Orelhas e Salto Dourado (x %.2f < %.2f)" % [
		label, peak_x, exit_x])

func send_touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	get_viewport().push_input(event, true)

func check_touch_grips() -> void:
	var pad := world.get_node("CanvasLayer").pad as Control
	pad.show()
	var stick: Vector2 = pad.global_position + pad.get("stick_center")
	var jump_button: Vector2 = pad.global_position + pad.get("jump_center")
	var unit: float = pad.get("unit")
	player.reset_moves()
	player.position = Vector3(127.18, 3.37, 0)
	player.velocity = Vector3.ZERO
	await frames(6)
	var up := stick + Vector2.UP * 62.0 * unit
	send_touch(4, up, true)
	await frames(25)
	check(player.pole == expansion.get_node("CascadeRuins/ClimbPole") and player.position.y > 3.9,
		"segurar cima no toque sobe o poste das Cascatas")
	send_touch(4, up, false)

	player.reset_moves()
	player.position = Vector3(132.10, 6.98, 0)
	player.velocity = Vector3(1.0, -.45, 0)
	var right := stick + Vector2.RIGHT * 62.0 * unit
	send_touch(4, right, true)
	var west_wall := expansion.get_node("CascadeRuins/WestWall")
	for frame in 18:
		await frames(1)
		if player.ledge == west_wall:
			break
	check(player.ledge == west_wall, "direcional segura a parede das Cascatas com aproximação lenta")
	send_touch(5, jump_button, true)
	await frames(2)
	send_touch(5, jump_button, false)
	send_touch(4, right, false)
	check(player.ledge == null and player.position.y > 7.54, "Pulo de toque sobe a parede das Cascatas")

	player.reset_moves()
	player.position = Vector3(208.57, 3.91, 0)
	player.velocity = Vector3.ZERO
	await frames(6)
	var vine := expansion.get_node("LookoutTrail/Vine")
	vine.clock = 0.0
	vine.rotation.z = 0.0
	var up_left := stick + Vector2(-45, -38) * unit
	send_touch(4, up_left, true)
	check(Input.is_action_pressed("climb") and Input.is_action_pressed("left"), "diagonal do toque mantém subir e esquerda")
	send_touch(5, jump_button, true)
	var grip := vine.get_node("Grip")
	for frame in 28:
		await frames(1)
		if player.pole == grip:
			break
	check(player.pole == grip, "pulo da margem chega ao cipó com o direcional de toque")
	send_touch(5, jump_button, false)
	send_touch(4, up_left, false)
	await frames(3)
	send_touch(4, right, true)
	send_touch(5, jump_button, true)
	await frames(2)
	check(player.pole == null and player.air_move == AirMotion.Move.POLE_JUMP and player.velocity.x > 0.0,
		"Pulo de toque solta o cipó na direção escolhida")
	send_touch(5, jump_button, false)
	for frame in 60:
		await frames(1)
		if player.position.x > 210 or player.is_on_floor():
			break
	send_touch(4, right, false)
	await frames(30)
	check(player.is_on_floor() and player.position.x > 208.2, "saída do cipó alcança a ilha de chegada")
	pad.release_all()

func _ready() -> void:
	Calm.enemies(get_tree())
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	await frames(5)
	check(Powers.carrot_progress() == "0/3", "fase limpa tem três cenouras opcionais")
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		carrot.monitoring = false
	# Start at the end of the original continuously tested route.
	player.position = Vector3(20.8, 1.85, 0)
	await frames(18)
	check(Game.treasure_progress() == "0/9", "fase nova exibe zero de nove tesouros")
	var crossing: Node3D = expansion.get_node("IslandCrossing")
	for island in ["FirstIsland", "LowIsland", "Ferry", "HighIsland"]:
		if not await jump_to(crossing.get_node(island), false, 0, 16 if island in ["Ferry", "HighIsland"] else 0):
			get_tree().quit(1)
			return
		if island == "Ferry":
			var before := player.position.x
			await frames(30)
			check(player.is_on_floor() and absf(player.position.x - before) > .1, "ferry transporta o jogador")
	var ruins := expansion.get_node("RuinsSection")
	# Approach the ruins from the last crossing island using a full jump.
	var landing := Marker3D.new()
	landing.name = "EntradaDasRuinas"
	ruins.add_child(landing)
	landing.position = Vector3(38.25, 1.54, 0)
	await jump_to(landing)
	Input.action_press("right")
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	check(await run_to(43, 130) and player.is_on_floor() and absf(player.position.y - 1.54) < .05,
		"travessia a pé pelo piso contínuo das ruínas")
	while player.is_rolling():
		await frames(1)
	check(await run_to(42.2, 260), "volta ao ponto de salto da passagem secreta")
	await frames(12)
	await jump_to(ruins.get_node("HiddenShelf"), true, 24)
	check(Save.data.get_value(Game.level.treasure_section, "ruins_alcove", false), "coleta na passagem secreta")
	landing.position = Vector3(47, 1.54, 0)
	check(await run_to(44.2, 100), "saída da prateleira chega ao caminho da ponte")
	Input.action_press("roll")
	await frames(2)
	Input.action_release("roll")
	check(await run_to(47, 100), "rolo abre caminho até a ponte")
	check(ruins.get_node_or_null("Patrol1") == null or ruins.get_node("Patrol1").defeated,
		"rolo derrota a patrulha no fim da rampa")
	check(Game.checkpoint.x > 46, "checkpoint da ponte")
	player.position.y = -9
	await frames(38)
	check(absf(player.position.x - Game.checkpoint.x) < .12 and player.is_on_floor(), "queda e respawn antes da ponte")
	check(await run_to(55.2, 170) and player.is_on_floor(), "travessia a pé da ponte")
	check(await run_to(62, 145) and player.is_on_floor() and absf(player.position.y - 2.3) < .05,
		"travessia a pé pelo piso contínuo do templo")
	check(Save.data.get_value(Game.level.treasure_section, "temple_crystal", false), "cristal lendário")
	stop_input()
	player.position = Vector3(20.8, 1.85, 0)
	player.velocity = Vector3.ZERO
	await frames(18)
	var route := expansion.get_node("TreasureRoute")
	var chest := route.get_node("GoldenChest") as Area3D
	var chest_lid := chest.get_node("Visual/Lid") as Node3D
	for i in range(1, 8):
		if i == 3:
			Game.health = 3
		var island := route.get_node("TreasureIsland" + str(i))
		if not await jump_to(island, i != 7, 0, 17 if i in [2, 3, 4, 5, 6] else 0):
			get_tree().quit(1)
			return
		if i == 3:
			var heart := route.get_node_or_null("Heart")
			check((heart == null or heart.taken) and Game.health == 3, "coração é coletado com vida cheia sem exceder o limite")
		if i == 6:
			check(chest_lid.rotation.x < -0.5, "animação de abertura do baú")
			check(not chest.get_node("Visual/Lock").visible, "a joia some ao abrir o baú")
	for claim in ["sapphire_route", "amethyst_route", "golden_chest"]:
		check(Save.data.get_value(Game.level.treasure_section, claim, false), claim)
	var camera := world.get_node("CameraRig") as Camera3D
	check(camera.position.x > 40 and camera.position.y > 6.0, "câmera acompanha a rota elevada")
	check(await run_to(49.25, 130), "saída da rota secreta")
	await frames(42)
	check(player.is_on_floor() and player.position.y < 2.1, "retorno da rota secreta à ponte")
	var rare_count: int = Game.counts[2]
	player.position.y = -9
	await frames(45)
	check(Game.counts[2] == rare_count and not chest.monitoring, "respawn preserva as coletas e o baú aberto")
	await test_meadow()
	check(Powers.unlocked.is_empty(), "fase completa com o moveset básico e zero poderes")
	get_tree().paused = false
	Audio.stop_all()
	world.queue_free()
	await frames(3)
	var from_disk := ConfigFile.new()
	Save.flush()
	check(from_disk.load(Save.PATH) == OK, "arquivo de recompensas gravado")
	check(from_disk.get_value("Jardins", "concluido", false)
		and from_disk.get_value("Jardins", "recorde", -1) >= Game.counts[0], "conclusão e recorde persistem em disco")
	for treasure_id in ["windwalk_cloud", "cascade_alcove", "corridor_high"]:
		check(from_disk.get_value(Game.level.treasure_section, treasure_id, false), "tesouro único gravado: " + treasure_id)
	Save.data = from_disk
	world = World.instantiate()
	add_child(world)
	player = world.get_node("Player")
	expansion = world.get_node("Expansion")
	await frames(3)
	route = world.get_node("Expansion/TreasureRoute")
	check(not route.has_node("Sapphire") and not route.has_node("Amethyst") and not route.has_node("GoldenChest"), "recarregamento não duplica tesouros")
	check(world.get_node("Expansion/FlowerMeadow").has_node("EntryCrate"), "caixas comuns voltam em nova partida")
	for treasure_path in ["WindWalk/WindTreasure", "CascadeRuins/CascadeTreasure", "SpikeCorridor/CorridorTreasure"]:
		check(not world.get_node("Expansion").has_node(treasure_path), "tesouro da expansão não reaparece: " + treasure_path)
	check(Game.treasure_progress() == "8/9" and Game.treasure_stars() == 2, "tesouros e estrelas permanecem ao reiniciar")
	for treasure_id in Game.treasure_ids:
		Save.claim(Game.level.treasure_section, treasure_id)
	check(Game.treasure_stars() == 3, "todos os tesouros rendem três estrelas")
	check(player.wind_feather_time == 0.0 and not player.health.crystal_guard,
		"itens temporários não passam para a nova partida")
	await test_cascade_recovery()
	player.position = Vector3(223.2, 3.91, 0)
	await frames(6)
	var fresh_boss := world.get_node("Expansion/LookoutTrail/Guardian")
	check(fresh_boss.active and fresh_boss.health == 3 and not Game.complete and Game.counts[2] == 0,
		"nova partida disponibiliza outra luta sem conceder a vitória")
	await test_optional_feather()
	await test_level_carrots()
	await check_powered_crossing("Caminho dos Ventos", Vector3(102.95, 2.73, 0), 125.0)
	await check_powered_crossing("Ruínas das Cascatas", Vector3(129.3, 5.65, 0), 155.2)
	await check_powered_crossing("Cachoeira principal", Vector3(134.6, 8.10, 0), 155.2)
	await check_powered_crossing("Corredor de Espinhos", Vector3(157.2, 5.2, 0), 187.0)
	world.queue_free()
	await frames(3)
	Save.data.erase_section_key("JardinsTesouros", "cascade_alcove")
	world = World.instantiate()
	add_child(world)
	await frames(4)
	player = world.get_node("Player")
	expansion = world.get_node("Expansion")
	check(Powers.carrot_progress() == "0/3" and Powers.unlocked.is_empty()
		and get_tree().get_nodes_in_group("golden_carrot").size() == 3,
		"reiniciar o mapa restaura as três cenouras e zera os poderes")
	for carrot in get_tree().get_nodes_in_group("golden_carrot"):
		var aura_material := carrot.get_node("Aura").get_active_material(0) as StandardMaterial3D
		check(aura_material.albedo_color.is_equal_approx(Powers.COLORS[carrot.power]),
			"aura usa a cor própria de " + String(carrot.power))
	await check_touch_grips()
	Powers.store(&"orelhas")
	await test_cascade_glide_route()
	Powers.begin()
	await test_level_carrots()
	get_tree().paused = false
	Audio.stop_all()
	await get_tree().create_timer(.5).timeout
	get_tree().quit(failures)
