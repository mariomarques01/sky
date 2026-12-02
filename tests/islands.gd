extends Node

var failures := 0

func check(condition: bool, description: String) -> void:
	print(("PASS " if condition else "FAIL ") + description)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	run.call_deferred()

func run() -> void:
	var tree := get_tree()
	var fixture := Node.new()
	tree.root.add_child(fixture)
	reparent(fixture)
	tree.change_scene_to_file(Scenes.ISLANDS[0][2])
	await tree.scene_changed

	var world := tree.current_scene
	var hud := world.get_node("CanvasLayer")
	var initial_size := get_window().size
	get_window().size = Vector2i(390, 844)
	Powers.store(&"orelhas")
	await frames(2)
	hud.layout()
	var reserve_rect := Rect2(hud.reserve_button.position, hud.reserve_button.size)
	var status_rect := Rect2(hud.status.position, hud.status.size * hud.status.scale)
	check(hud.reserve_button.visible and reserve_rect.size.y >= hud.pad.minimum_target
		and not reserve_rect.intersects(status_rect), "reserva tem alvo mínimo e fica fora do painel")
	get_window().size = initial_size
	hud.use_reserve()
	hud.toggle_pause()
	hud.show_help()
	check(hud.help.visible and "Impacto vertical" in hud.help.text, "pausa abre a tela Como jogar")
	hud.show_help()
	hud.show_island_map()
	check(hud.island_buttons[1].disabled, "mapa bloqueia o Ocaso antes dos Jardins")
	hud.show_island_map()
	hud.toggle_pause()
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
	check(not Save.data.get_value("dicas", "rolo", false), "rolar não ativa instrução automática")
	Game.finish_level()
	hud.next_level.pressed.emit()
	await tree.scene_changed

	world = tree.current_scene
	player = world.get_node("Player") as CharacterBody3D
	check(Game.level.save_section == "Ocaso" and Game.treasure_progress() == "0/3",
		"Próxima fase abre uma nova ilha com seção e tesouros próprios")
	check(Scenes.is_island_unlocked(1) and tree.get_nodes_in_group("golden_carrot").size() == 2,
		"conclusão dos Jardins desbloqueia os dois poderes do Ocaso")
	var jump_carrot := world.get_node("CarrotJump") as Area3D
	player.position = jump_carrot.position
	player.velocity = Vector3.ZERO
	await frames(10)
	check(Powers.has(&"salto_dourado") and Save.data.get_value("Ocaso", "cenoura_ocaso_salto", false)
		and not Save.data.has_section_key("Jardins", "cenoura_ocaso_salto"),
		"cenoura grava o progresso na ilha e concede o poder")
	var wall_checkpoint := world.get_node("WallCheckpoint") as Area3D
	player.position = Vector3(17.8, .65, 0)
	player.velocity = Vector3(4.0, 1.0, 0)
	Input.action_press("right")
	for frame in 15:
		if player.wall_time > 0.0:
			break
		await frames(1)
	check(player.wall_time > 0.0, "parede oferece janela de salto ao encostar no ar")
	Input.action_press("jump")
	await frames(2)
	check(player.air_move == &"WallKick", "pulo usa o impulso da parede")
	await frames(26)
	Input.action_release("jump")
	await frames(1)
	Input.action_press("jump")
	await frames(122)
	Input.action_release("jump")
	Input.action_release("right")
	check(wall_checkpoint.activated or player.global_position.x > 24.0,
		"parede permite subir até a segunda ilha de pouso")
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
	for expected in [2, 1, 0]:
		player.strike_index = 0
		player.strike_time = .10
		boss.contact_player(player)
		player.reset_moves()
		check(boss.health == expected, "golpe reduz a vida do Guardião do Ocaso")
		await frames(65)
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
	tree.quit(failures)
