extends Node

const Calm = preload("res://tests/calm.gd")
const AirMotion = preload("res://player/states/air_motion.gd")

@onready var arena := $Arena
@onready var player := $Arena/Player
var failures := 0
var boss_spores := false

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func _ready() -> void:
	Calm.enemies(get_tree())
	await check_patrol_sight()
	var crawler := preload("res://enemies/mushroom/Mushroom.tscn").instantiate() as Area3D
	crawler.position = Vector3(-30, 0, 0)
	arena.add_child(crawler)
	player.set_physics_process(false)
	player.position = crawler.position
	player.start_roll()
	for frame in 4:
		await frames(1)
		if crawler.defeated:
			break
	check(crawler.defeated and player.is_rolling(), "contato com rolo derrota rastejante")
	check(Game.is_hit_stopped() and player.roll_burst.global_position.distance_to(crawler.global_position) < .2
		and Audio.voices.any(func(voice: AudioStreamPlayer) -> bool:
			return voice.playing and voice.stream == Audio.EFFECTS[&"stomp"] and voice.volume_db == -7.0),
		"acerto do rolo aplica hit stop, efeito no contato e som de impacto")
	Game.cancel_hit_stop()
	player.reset_moves()
	player.position = Vector3.ZERO
	player.set_physics_process(true)
	Game.begin()
	await frames(5)
	var barrel := arena.get_node("RollingBarrel") as RigidBody3D
	var top := barrel.position
	await frames(60)
	check(barrel.position.x < top.x and barrel.position.y < top.y and absf(barrel.position.z) < .001,
		"barril desce a inclinação no plano")
	player.set_physics_process(false)
	player.position = barrel.position - Vector3.UP * .35
	player.start_roll()
	await frames(5)
	check(not is_instance_valid(barrel), "rolo quebra o barril")
	player.reset_moves()
	await check_barrel_graze()
	var spike := $Arena/Spiked
	spike.position.x = spike.limits.x
	spike.direction = -1
	spike.turn_remaining = 0.0
	await frames(1)
	check(spike.direction == -1 and is_equal_approx(spike.turn_remaining, .15), "espinhos sinalizam a virada no limite")
	await frames(8)
	check(spike.direction == -1 and spike.visual.scale.y < spike.visual_scale.y, "espinhos mantêm a direção durante a antecipação")
	await frames(1)
	check(spike.direction == 1, "espinhos viram após 150 ms")
	player.position = spike.position + Vector3.UP * .55
	player.velocity.y = -4
	await frames(3)
	check(Game.health == 3 and spike.attack_target == player and not spike.defeated, "stomp normal nos espinhos sinaliza dano")
	player.position.x -= 5.0
	await frames(12)
	check(Game.health == 3 and spike.attack_target == null, "sair do alcance cancela o ataque")
	player.position = spike.position + Vector3.UP * .55
	player.start_roll()
	await frames(3)
	check(spike.attack_target == player, "novo contato inicia outra antecipação")
	await frames(9)
	check(Game.health == 2 and not spike.defeated and not player.is_rolling(), "espinhos causam dano após a antecipação")
	player.air_move = AirMotion.Move.GROUND_POUND
	player.ground_pound.emit(spike.position)
	check(spike.defeated, "impacto vertical derrota espinhos")
	player.reset_moves()
	var flyer := $Arena/Flyer
	var start: Vector3 = flyer.position
	await frames(10)
	check(absf(flyer.position.y - start.y) > .001 and absf(flyer.position.x - start.x) > .001, "voo senoidal")
	player.position = flyer.position + Vector3.UP * .6
	player.velocity.y = -4
	flyer.contact_player(player)
	check(flyer.defeated and player.velocity.y > 0, "stomp no voador dá quique")
	var low_flyer := preload("res://enemies/variants/flyer.tscn").instantiate() as Area3D
	low_flyer.position = Vector3(-30, 0, 0)
	arena.add_child(low_flyer)
	player.position = low_flyer.position
	player.start_roll()
	for frame in 4:
		await frames(1)
		if low_flyer.defeated:
			break
	check(low_flyer.defeated and player.is_rolling() and not low_flyer.is_in_group("crawler"),
		"rolo derrota o voador baixo sem trocar o modelo")
	Game.cancel_hit_stop()
	player.reset_moves()

	player.stun = 0
	player.position = $Arena/Cannon.position
	await frames(5)
	check(player.cannon == $Arena/Cannon, "canhão captura por sobreposição")
	var cannon = $Arena/Cannon
	var pitch: float = cannon.carriage.rotation.z
	cannon.launch_velocity()
	check(not cannon.muzzle_flash.visible, "consultar a mira não dispara o efeito")
	await frames(12)
	check(not is_equal_approx(cannon.carriage.rotation.z, pitch), "modelo do canhão acompanha a mira")
	player.set_physics_process(true)
	Input.action_press("jump")
	await frames(2)
	player.set_physics_process(false)
	Input.action_release("jump")
	check(player.cannon == null and player.velocity.y > 0, "canhão lança o jogador")
	check(cannon.muzzle_flash.visible and cannon.carriage.position.x < cannon.rest_position.x, "disparo produz clarão e recuo")
	await frames(20)
	check(not cannon.muzzle_flash.visible and cannon.carriage.position.is_equal_approx(cannon.rest_position), "clarão termina e canhão volta à posição")
	cannon.barrel_launcher = true
	cannon.update_visuals()
	var mouth: Vector3 = cannon.muzzle.global_position
	var barrel_shot := preload("res://enemies/barrels/Rolling.tscn").instantiate() as RigidBody3D
	arena.add_child(barrel_shot)
	cannon.launch_barrel(barrel_shot)
	check(mouth.x < cannon.global_position.x and barrel_shot.global_position.is_equal_approx(mouth)
		and barrel_shot.linear_velocity.x < 0 and cannon.muzzle.global_basis.y.normalized().dot(barrel_shot.linear_velocity.normalized()) > .99,
		"canhão aponta para a esquerda e lança o barril pela boca")
	check(cannon.muzzle_flash.visible and cannon.carriage.position.x > cannon.rest_position.x,
		"disparo de barril acende o clarão e recua em sentido oposto")
	barrel_shot.queue_free()
	var grip := $Arena/Vine/Grip
	player.position = grip.to_global(Vector3.UP)
	Input.action_press("climb")
	player.try_grab_pole()
	Input.action_release("climb")
	check(player.pole == grip, "cipó usa a ação de escalada")
	var height: float = player.pole_height
	await frames(10)
	player.update_pole(0, .016)
	check(player.position.distance_to(grip.to_global(Vector3.UP * height)) < .01, "jogador acompanha o balanço")
	player.reset_moves()
	arena.child_entered_tree.connect(func(child: Node) -> void:
		if child.get_script() == preload("res://environment/effects/sparkles.gd") and child.tint == Color("#ffca83"):
			boss_spores = child.burst_amount == 8
	)
	await check_stone_shell()
	var phase_loop := preload("res://audio/music/celestial_gardens_loop.wav")
	Audio.play_stage_music(null, phase_loop)
	await check_boss(phase_loop)
	Audio.stop_all()
	await get_tree().create_timer(.5).timeout
	get_tree().quit(failures)

func check_patrol_sight() -> void:
	var patrol := preload("res://enemies/mushroom/Mushroom.tscn").instantiate() as Area3D
	patrol.position = Vector3(-5.5, 0, 0)
	patrol.limits = Vector2(-5.5, -3.8)
	arena.add_child(patrol)
	player.set_physics_process(false)
	player.position = Vector3(-3, 0, 0)
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.2, 2.0, 2.0)
	collider.shape = box
	wall.position = Vector3(-4.4, 1.0, 0)
	wall.add_child(collider)
	arena.add_child(wall)
	await frames(3)
	check(not patrol.pursuing, "parede bloqueia a visão da patrulha")
	wall.queue_free()
	await frames(3)
	check(patrol.pursuing and patrol.alert_remaining > 0.0, "patrulha reage ao avistar o jogador")
	var start_x := patrol.position.x
	await frames(24)
	check(patrol.position.x > start_x + .2, "patrulha avança após a reação de alerta")
	patrol.queue_free()

func check_barrel_graze() -> void:
	var barrel := preload("res://enemies/barrels/Rolling.tscn").instantiate() as RigidBody3D
	barrel.freeze = true
	barrel.position = Vector3(100, 1, 0)
	arena.add_child(barrel)
	player.position = barrel.position + Vector3(0, 1, 0)
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	await frames(3)
	player.set_physics_process(false)
	var gold: int = Game.counts[0]
	var health_before: int = Game.health
	for attempt in 2:
		for x in [-1.8, -.65, 0.0, .65, 1.8]:
			player.position = barrel.position + Vector3(x, .92, 0)
			await frames(4)
		check(Game.counts[0] == gold + 1 and Game.health == health_before,
			"salto limpo rende apenas um cristal por barril, passagem %d" % (attempt + 1))
	barrel.queue_free()

func hit_boss(boss: Area3D) -> void:
	player.air_move = AirMotion.Move.GROUND_POUND
	player.velocity.y = -6.0
	boss.contact_player(player)
	player.reset_moves()

func wait_for_fury(boss: Area3D) -> void:
	for frame in 220:
		if boss.action != boss.Action.FURY:
			return
		await frames(1)

func wait_for_impact() -> void:
	for frame in 8:
		if not Game.is_hit_stopped():
			break
		await frames(1)

func check_boss(phase_loop: AudioStreamWAV) -> void:
	var boss := $Arena/Guardian
	var camera := $Arena/CameraRig
	var bar: ProgressBar = $Arena/CanvasLayer.boss_bar
	var checkpoint: Vector3 = boss.position + Vector3.LEFT * 9.0
	Game.activate_checkpoint(checkpoint)
	player.position = boss.position + Vector3.LEFT * 4
	await frames(2)
	check(camera.arena_locked and bar.visible and bar.value == 3, "ativação fixa a câmera e mostra três pontos de vida")
	check(Audio.current_track == boss.GUARDIAN_MUSIC and Audio.spare_music.playing,
		"ativação do Guardião inicia o fade entre as faixas")
	check(boss.action == boss.Action.WINDUP and boss.flashing and boss._jump_phase(),
		"primeira fase sinaliza o salto ao ativar")
	player.health.shield = 1.0
	for move in [&"Roll", &"Slide", &"SlopeSlide"]:
		player.roll_remaining = 1.0 if move == &"Roll" else 0.0
		player.sliding = move == &"Slide"
		player.slope_slide = move == &"SlopeSlide"
		player.air_move = AirMotion.Move.NONE
		boss.contact_player(player)
		check(boss.health == 3 and not Game.is_hit_stopped(), "%s não acerta o Guardião" % move)
	player.reset_moves()
	player.sliding = false
	hit_boss(boss)
	check(boss.health == 2 and bar.value == 2 and Game.is_hit_stopped(), "golpe no chefe atualiza o HUD e pausa a física")
	var health_before: int = Game.health
	check(boss.action == boss.Action.FURY and boss.flashing, "acerto dispara a fúria")
	await wait_for_impact()
	await frames(50)
	var shards := arena.get_children().filter(func(node: Node) -> bool: return node is Node3D and node.has_node("Shard"))
	check(shards.size() >= 1 and Game.health == health_before, "fúria avisa onde os cristais vão cair antes do dano")
	hit_boss(boss)
	check(boss.health == 2, "Guardião fica protegido durante a fúria")
	await wait_for_fury(boss)
	var attack_start: Vector3 = boss.position
	check(attack_start.is_equal_approx(boss.origin), "fúria termina no centro da arena")
	await frames(26)
	check(boss.action == boss.Action.WINDUP and boss.position.is_equal_approx(attack_start),
		"chefe fica parado durante a antecipação da investida")
	await frames(13)
	check(boss.position.x < attack_start.x and not boss.flashing,
		"segunda fase investe só depois da antecipação")
	for frame in 70:
		if boss.action == boss.Action.WINDUP:
			break
		await frames(1)
	check(boss.action == boss.Action.WINDUP and boss.flashing and boss.position.y == boss.origin.y
		and boss.alternate_attack and boss._attack_duration() > boss.CHARGE_TIME,
		"investida alterna o ritmo e começa com uma nova antecipação")
	player.position = boss.position
	player.velocity = Vector3.ZERO
	player.health.shield = 0.0
	Game.health = 1
	boss.contact_player(player)
	check(Game.health == 1, "contato durante a antecipação dá tempo para reagir")
	player.position = boss.origin + Vector3.RIGHT * 4.0
	for frame in 40:
		if boss.action == boss.Action.ATTACK:
			break
		await frames(1)
	player.position = boss.position
	check(Game.health == 1, "jogador chega ao contato de rolo com um ponto de vida")
	player.start_roll()
	boss.contact_player(player)
	check(Game.health == 0 and not boss.active and not camera.arena_locked
		and boss.health == 3 and boss.position.is_equal_approx(boss.origin) and not bar.visible,
		"rolar contra o Guardião durante o ataque causa dano e reinicia a luta")
	check(Audio.current_track == phase_loop, "morte restaura a faixa da fase")
	player.set_physics_process(true)
	await frames(25)
	player.set_physics_process(false)
	check(player.global_position.distance_to(checkpoint) < .2 and Game.health == 3 and not boss.active,
		"respawn no checkpoint deixa a arena inativa")

	player.position = boss.origin + Vector3.LEFT * 4
	await frames(2)
	check(boss.active and bar.visible and bar.value == 3, "voltar à arena inicia outra luta com vida cheia")
	hit_boss(boss)
	await wait_for_fury(boss)
	hit_boss(boss)
	check(boss.health == 1 and bar.value == 1 and boss.flashing, "terceira fase inicia com a fúria")
	player.position = boss.origin + Vector3.LEFT * 6
	await wait_for_fury(boss)
	attack_start = boss.position
	await frames(26)
	check(boss.position.is_equal_approx(attack_start) and boss.action == boss.Action.WINDUP,
		"chefe fica parado durante a antecipação das ondas")
	await frames(10)
	check(boss.waves.visible and boss.right_wave.position.x > 0.0 and boss.left_wave.position.x < 0.0
		and boss.position.is_equal_approx(attack_start), "terceira fase lança ondas após a antecipação")
	await frames(26)
	player.air_move = AirMotion.Move.GROUND_POUND
	player.velocity.y = -6.0
	boss.contact_player(player)
	player.reset_moves()
	check(boss.defeated and not bar.visible and camera.defeat_target == boss.visual
		and not arena.has_node("GuardianCrystal") and not Game.complete,
		"derrota enquadra o chefe e aguarda os efeitos antes da recompensa")
	await frames(34)
	check(boss_spores and not arena.has_node("GuardianCrystal"), "partículas da derrota aparecem antes do cristal")
	await frames(32)
	var crystal := arena.get_node_or_null("GuardianCrystal") as Area3D
	check(not is_instance_valid(boss) and is_instance_valid(crystal) and not camera.arena_locked
		and Audio.current_track == phase_loop and not Game.complete,
		"cristal aparece, câmera volta ao jogador e música da fase retorna")
	if crystal:
		player.position = crystal.position
		await frames(4)
	var victory_playing := false
	for voice in Audio.voices:
		victory_playing = victory_playing or (voice.stream == Audio.EFFECTS[&"victory"] and voice.playing)
	check(Game.complete and victory_playing and not Audio.music.playing, "coletar o cristal conclui a fase antes do jingle")

func check_stone_shell() -> void:
	var shell := preload("res://enemies/variants/StoneShell.tscn").instantiate() as Area3D
	shell.position = Vector3(10.8, 0, 0)
	shell.limits = Vector2(10.1, 11.4)
	arena.add_child(shell)
	player.position = shell.position + Vector3.UP * .55
	player.velocity.y = -4
	shell.contact_player(player)
	player.start_roll()
	shell.contact_player(player)
	check(shell.is_in_group("slam_target") and not shell.defeated, "casco resiste a pisão e rolo")
	player.reset_moves()
	player.position = shell.position + Vector3.UP * 1.55
	player.air_move = AirMotion.Move.GROUND_POUND
	player.velocity.y = -9.0
	player.set_physics_process(true)
	await frames(16)
	player.set_physics_process(false)
	check(shell.defeated, "ground pound no chão derrota o casco")
	var rock := arena.get_node_or_null("RollingStone") as CharacterBody3D
	check(is_instance_valid(rock) and absf(rock.position.x - shell.position.x) < .05,
		"Casco derrotado vira Pedra Rolante no mesmo lugar")
	if not is_instance_valid(rock):
		return
	player.position.x = rock.position.x - 2.0
	await frames(4)
	var crate := preload("res://worlds/world_01/level_01/expansion/SurpriseCrate.tscn").instantiate() as StaticBody3D
	crate.position = rock.position + Vector3.RIGHT * 2.0
	arena.add_child(crate)
	var patrol := preload("res://enemies/mushroom/Mushroom.tscn").instantiate() as Area3D
	patrol.position = rock.position + Vector3.RIGHT * 2.7
	patrol.speed = 0.0
	arena.add_child(patrol)
	player.position = rock.position - Vector3.RIGHT * .5
	player.facing = 1.0
	player.start_roll()
	var start_x := rock.position.x
	await frames(8)
	check(rock.roll_direction > 0 and rock.position.x > start_x + .4, "rolo empurra a Pedra Rolante")
	player.reset_moves()
	player.position.y += 4.0
	await frames(34)
	check(not is_instance_valid(crate), "Pedra Rolante quebra a caixa no caminho")
	check(not is_instance_valid(patrol) or patrol.defeated, "Pedra Rolante derrota uma patrulha no caminho")
	if is_instance_valid(rock):
		rock.queue_free()
	shell.queue_free()
