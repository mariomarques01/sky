extends Node

const Calm = preload("res://tests/calm.gd")
const AirMotion = preload("res://player/states/air_motion.gd")

var failures := 0

func check(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func _ready() -> void:
	Calm.enemies(get_tree())
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func run() -> void:
	var tree := get_tree()
	var fixture := Node.new()
	tree.root.add_child(fixture)
	reparent(fixture)
	tree.change_scene_to_file("res://ui/title/title_screen.tscn")
	await tree.scene_changed
	var opening := tree.current_scene
	opening.start_button.pressed.emit()
	opening.menu.get_child(0).pressed.emit()
	await frames(1)
	var selection = opening.panel.get_child(1)
	check(selection.is_visible_in_tree() and not selection.island_buttons[0].disabled
		and selection.island_buttons[1].disabled and "BLOQUEADA" in selection.island_buttons[1].text,
		"Jogar abre o mapa inicial com Ocaso bloqueado")
	check(selection.island_buttons[0].has_focus(), "mapa dá foco à primeira ilha disponível")
	selection.island_buttons[0].pressed.emit()
	await tree.scene_changed

	var world := tree.current_scene
	var hud := world.get_node("CanvasLayer")
	var initial_size := get_window().size
	get_window().size = Vector2i(390, 844)
	Powers.store(&"orelhas")
	await frames(2)
	hud.layout()
	var reserve_rect := Rect2(hud.reserve_button.position, hud.reserve_button.size)
	var status_rect := Rect2(hud.status_view.status.position, hud.status_view.status.size * hud.status_view.status.scale)
	check(hud.reserve_button.visible and reserve_rect.size.y >= hud.pad.minimum_target
		and not reserve_rect.intersects(status_rect), "reserva tem alvo mínimo e fica fora do painel")
	get_window().size = initial_size
	hud.use_reserve()
	hud.toggle_pause()
	hud.pause_menu.show_help()
	check(hud.pause_menu.help.visible and "Impacto vertical" in hud.pause_menu.help.text, "pausa abre a tela Como jogar")
	hud.pause_menu.show_help()
	check(not hud.pause_menu.island_map.is_visible_in_tree(), "mapa não aparece na pausa")
	hud.toggle_pause()
	check(not hud.pause_menu.island_map.is_visible_in_tree(), "retomar não abre o mapa")
	hud.pause_menu.restart.pressed.emit()
	await tree.scene_changed
	world = tree.current_scene
	hud = world.get_node("CanvasLayer")
	check(not hud.pause_menu.island_map.is_visible_in_tree(), "reiniciar a fase não abre o mapa")
	hud.notice.hide()
	var player := world.get_node("Player") as CharacterBody3D
	player.position = Vector3(-8.57, .03, 0)
	player.velocity = Vector3.ZERO
	await frames(12)
	player.facing = -1
	Input.action_press("left")
	Input.action_press("roll")
	await frames(1)
	Input.action_release("roll")
	await frames(116)
	Input.action_release("left")
	var practice := world.get_node("RollPractice")
	var survivors := tree.get_nodes_in_group("crawler").filter(
		func(crawler: Area3D) -> bool: return crawler.get_parent() == practice and not crawler.defeated)
	var crate := practice.get_node_or_null("RollCrate")
	check(survivors.is_empty() and (not crate or crate.broken),
		"rolo derrota três rastejantes e quebra a caixa sob o teto dos Jardins")
	check(Game.checkpoint.x < -16.0, "travessia de rolo chega ao checkpoint")
	check(Save.data.get_value("DicasJardins", "roll", false), "dica de rolo aparece junto ao teto")
	Game.finish_level()
	check(hud.pause_menu.island_map.is_visible_in_tree() and hud.pause_menu.result.is_visible_in_tree()
		and hud.pause_menu.next_level.is_visible_in_tree() and not hud.pause_menu.island_map.island_buttons[1].disabled,
		"conclusão mostra mapa, resultado, Próxima fase e Ocaso desbloqueado")
	hud.pause_menu.next_level.pressed.emit()
	await tree.scene_changed

	world = tree.current_scene
	hud = world.get_node("CanvasLayer")
	player = world.get_node("Player") as CharacterBody3D
	check(Game.level.save_section == "Ocaso" and Game.treasure_progress() == "0/3",
		"Próxima fase abre uma nova ilha com seção e tesouros próprios")
	check(Scenes.is_island_unlocked(1) and tree.get_nodes_in_group("golden_carrot").size() == 2,
		"conclusão dos Jardins desbloqueia os dois poderes do Ocaso")
	var shy := world.get_node("ShySlime") as Area3D
	var home_x := shy.position.x
	player.set_physics_process(false)
	player.position = shy.position + Vector3.LEFT * 1.7
	player.velocity = Vector3.ZERO
	await frames(31)
	check(shy.position.x > home_x + .25, "novo slime foge ao ver o jogador")
	player.position.x = home_x - 4.0
	await frames(100)
	check(absf(shy.position.x - home_x) < .04, "novo slime volta quando perde o jogador de vista")
	player.position = shy.position + Vector3.UP * .6
	player.velocity.y = -4.0
	shy.contact_player(player)
	check(shy.defeated and player.velocity.y > 0, "pisão derrota o novo slime e dá ressalto")
	Game.cancel_hit_stop()
	player.set_physics_process(true)
	var rolling_target := preload("res://enemies/variants/ShySlime.tscn").instantiate() as Area3D
	add_child(rolling_target)
	rolling_target.set_physics_process(false)
	player.start_roll()
	rolling_target.take_roll_hit(player)
	check(rolling_target.defeated, "rolo também derrota o novo slime")
	Game.cancel_hit_stop()
	player.stop_roll()
	rolling_target.queue_free()
	var jump_carrot := world.get_node("CarrotJump") as Area3D
	player.position = jump_carrot.position
	player.velocity = Vector3.ZERO
	await frames(10)
	check(Powers.has(&"salto_dourado") and Save.data.get_value("Ocaso", "cenoura_ocaso_salto", false)
		and not Save.data.has_section_key("Jardins", "cenoura_ocaso_salto"),
		"cenoura grava o progresso na ilha e concede o poder")
	Powers.begin()
	var wall_checkpoint := world.get_node("WallCheckpoint") as Area3D
	player.position = Vector3(17.8, .65, 0)
	player.velocity = Vector3(4.0, 1.0, 0)
	Input.action_press("right")
	for frame in 15:
		if player.wall_time > 0.0:
			break
		await frames(1)
	check(player.wall_time > 0.0, "parede oferece janela de salto ao encostar no ar")
	hud.notice.hide()
	hud.show_context_hints()
	check(Save.data.get_value("DicasOcaso", "wall", false)
		and not Save.data.get_value("DicasJardins", "wall", false),
		"dica de parede é registrada separadamente no Ocaso")
	for scheme in [InputEventScreenTouch.new(), InputEventKey.new(), InputEventJoypadButton.new()]:
		scheme.pressed = true
		hud._input(scheme)
		check(hud.notice.text == hud.CONTEXT_HINTS[&"wall"][hud.input_kind], "dica troca com o esquema de entrada")
	check(not hud.context_hint(&"wall"), "a mesma dica não se repete na ilha")
	Input.action_press("jump")
	await frames(2)
	check(player.air_move == AirMotion.Move.WALL_KICK, "pulo usa o impulso da parede")
	await frames(26)
	Input.action_release("jump")
	await frames(1)
	Input.action_press("jump")
	await frames(122)
	Input.action_release("jump")
	Input.action_release("right")
	check(wall_checkpoint.activated or player.global_position.x > 24.0,
		"parede permite subir até a segunda ilha de pouso")
	var flyer := world.get_node("BalconyFlyer") as Area3D
	player.reset_moves()
	player.position = flyer.position + Vector3(0, 1.48, 0)
	player.velocity = Vector3.ZERO
	await frames(3)
	player.jumps = player.jump_capacity()
	player.coyote = 0.0
	Input.action_press("jump")
	for frame in 35:
		if not is_instance_valid(flyer) or flyer.defeated:
			break
		await frames(1)
	var bounced: bool = not is_instance_valid(flyer) or flyer.defeated
	check(bounced and player.velocity.y > 0.0, "slime da sacada oferece ressalto")
	Input.action_press("left")
	for frame in 55:
		await frames(1)
		if player.position.x < 20.55:
			break
	Input.action_release("left")
	await frames(55)
	Input.action_release("jump")
	check(Save.data.get_value("OcasoTesouros", "ocaso_muralha", false),
		"ressalto opcional alcança o tesouro na sacada")
	for path in ["RollCheckpoint", "WallCheckpoint", "WindWalk/WindCheckpoint", "ArenaCheckpoint"]:
		var checkpoint := world.get_node(path) as Area3D
		player.position = checkpoint.global_position
		player.velocity = Vector3.ZERO
		await frames(8)
		check(checkpoint.activated, "checkpoint do Ocaso acessível: " + path)
	var chest := world.get_node("ArenaTreasure") as Area3D
	player.position = chest.global_position + Vector3.UP * .25
	player.velocity = Vector3.ZERO
	await frames(15)
	check(Save.data.get_value("OcasoTesouros", "ocaso_arena", false)
		and Save.data.get_value("Ocaso", "estrelas", 0) == Game.treasure_stars()
		and Game.treasure_stars() >= 1
		and not Save.data.has_section_key("JardinsTesouros", "ocaso_arena"),
		"tesouro e estrela do Ocaso são registrados na própria ilha")
	var boss := world.get_node("Guardian") as Area3D
	player.position = boss.position + Vector3(-4.5, 1.4, 0)
	player.set_physics_process(false)
	await frames(2)
	check(boss.active and not boss._jump_phase(), "Guardião do Ocaso começa pela investida")
	player.velocity.y = -5.0
	player.position = boss.position + Vector3(0, 1.0, 0)
	boss.contact_player(player)
	check(boss.health == 3, "pisão fora da abertura não acerta o Guardião do Ocaso")
	player.position.x -= 4.0
	for frame in 100:
		if boss.charge_recovery:
			break
		await frames(1)
	check(boss.charge_recovery and boss.flashing, "investida termina em uma abertura sinalizada")
	player.position = boss.position + Vector3(0, 1.0, 0)
	player.velocity.y = -5.0
	boss.contact_player(player)
	check(boss.health == 2 and player.velocity.y > 0.0, "pisão na recuperação causa dano e ressalto")
	check(boss.action == boss.Action.FURY, "acerto dispara a fúria do Guardião")
	player.position = boss.origin + Vector3(-7.0, 1.5, 0)
	player.velocity = Vector3.ZERO
	await wait_for_fury(boss)
	check(tree.get_nodes_in_group("arena_helper").size() == 1, "fúria do Ocaso chama um ajudante")
	for expected in [1, 0]:
		player.air_move = AirMotion.Move.GROUND_POUND
		player.velocity.y = -6.0
		boss.contact_player(player)
		player.reset_moves()
		check(boss.health == expected, "golpe reduz a vida do Guardião do Ocaso")
		player.position = boss.origin + Vector3(-7.0, 1.5, 0)
		player.velocity = Vector3.ZERO
		if expected > 0:
			await wait_for_fury(boss)
		else:
			await frames(90)
	var finish_beacon := world.get_node_or_null("GuardianCrystal") as Area3D
	check(finish_beacon != null, "Guardião do Ocaso entrega a meta")
	if finish_beacon:
		player.position = finish_beacon.global_position
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		await frames(8)
	check(Game.complete and Save.data.get_value("Ocaso", "concluido", false)
		and Save.data.get_value("Ocaso", "recorde", 0) >= 1,
		"conclusão e recorde do Ocaso são gravados pela meta")
	await test_splits()
	tree.quit(failures)

func wait_for_fury(boss: Area3D) -> void:
	for frame in 240:
		if not is_instance_valid(boss) or boss.action != boss.Action.FURY:
			return
		await frames(1)

func test_splits() -> void:
	var level := Game.LevelDefinition.new()
	level.save_section = "ParciaisTeste"
	Save.write(level.save_section, "concluido", true)
	Save.write(level.save_section, "melhor_tempo", 25.0)
	Game.begin([], level)
	Game.run_time = 9.0
	Game.activate_checkpoint(Vector3.ZERO, &"Primeiro")
	check(is_nan(Game.checkpoint_delta), "save antigo aguarda uma chegada com parciais")
	Game.run_time = 30.0
	Game.finish_level()
	var reloaded := ConfigFile.new()
	check(reloaded.load(Save.PATH) == OK and reloaded.get_value(level.save_section, "melhor_tempo") == 25.0,
		"save mantém o recorde antigo ao gravar o primeiro percurso com parciais")
	var record: Dictionary = reloaded.get_value(level.save_section, "melhor_partida_com_parciais")
	check(record["total"] == 30.0 and record["parciais"][&"Primeiro"] == 9.0,
		"parciais e total do mesmo percurso sobrevivem à gravação")
	Game.begin([], level)
	Game.run_time = 8.0
	Game.activate_checkpoint(Vector3.ZERO, &"Primeiro")
	check(Game.checkpoint_delta == -1.0, "checkpoint mais rápido mostra a diferença")
	Game.run_time = 11.0
	Game.activate_checkpoint(Vector3.ZERO, &"Primeiro")
	check(is_nan(Game.checkpoint_delta) and Game.splits[&"Primeiro"] == 8.0,
		"revisitar o checkpoint conserva a primeira passagem")
	Game.begin([], level)
	Game.run_time = 10.0
	Game.activate_checkpoint(Vector3.ZERO, &"Primeiro")
	check(Game.checkpoint_delta == 1.0, "reinício descarta parcial abandonado")
	Game.run_time = 29.0
	Game.finish_level()
	Game.begin([], level)
	check(Game.split_reference[&"Primeiro"] == 10.0, "melhor tempo total substitui todos os parciais juntos")
	var elapsed := Game.run_time
	get_tree().paused = true
	await frames(12)
	check(Game.run_time == elapsed, "o cronômetro não avança em pausa")
	get_tree().paused = false
	Game.begin()
	check(Game.split_reference.size() != 1 or not Game.split_reference.has(&"Primeiro"),
		"outra ilha não usa a referência da partida anterior")
