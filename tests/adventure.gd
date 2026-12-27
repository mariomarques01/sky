extends Node

const Calm = preload("res://tests/calm.gd")
## Tocas, medalhas, Cenoura-Cometa e mistura de som nas duas ilhas.

var world: Node3D
var player: CharacterBody3D
var failures := 0

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func release() -> void:
	for action in [&"left", &"right", &"jump", &"climb", &"crouch", &"roll"]:
		Input.action_release(action)

func place(point: Vector3) -> void:
	release()
	while player.recovery > 0.0:
		await frames(1)
	player.reset_moves()
	player.position = point
	player.velocity = Vector3.ZERO
	player.stun = 0.0
	Game.health = 3
	await frames(10)

func _ready() -> void:
	Calm.enemies(get_tree())
	process_mode = PROCESS_MODE_ALWAYS
	await visit("res://worlds/world_01/level_01/World_01_Level_01.tscn", "Expansion/Adventure", {
		# Where a player stands before jumping, and which way to lean.
		"SunMedal1": Vector3(30.1, 1.3, 1), "SunMedal2": Vector3(-60.0, 2.12, 0), "SunMedal3": Vector3(111.0, 3.17, 1),
		"SunMedal4": Vector3(142.9, 8.95, 0), "SunMedal5": Vector3(199.6, 3.6, 0),
	})
	await visit("res://worlds/world_01/level_02/World_01_Level_02.tscn", "DuskPath", {
		"SunMedal1": Vector3(18.9, 2.25, 0), "SunMedal2": Vector3(-58.8, 3.15, 1), "SunMedal3": Vector3(98.8, 9.45, 0),
		"SunMedal4": Vector3(123.4, 9.55, 1), "SunMedal5": Vector3(181.4, 6.45, 0),
	})
	Audio.stop_all()
	await get_tree().create_timer(.2).timeout
	get_tree().quit(failures)

func visit(path: String, section_path: String, medals: Dictionary) -> void:
	world = load(path).instantiate()
	world.process_mode = PROCESS_MODE_PAUSABLE
	add_child(world)
	player = world.get_node("Player")
	await frames(4)
	var island: String = Game.level.title
	var section := world.get_node(section_path)
	check(Game.medal_total == 5 and Game.medal_progress() == "0/5", island + " tem cinco medalhas")
	await test_burrow(island, section)
	for id: String in medals:
		if id == "SunMedal2":
			for part in section.find_children("*", "CollisionShape3D", true, false):
				if part.get_parent().name.begins_with("RoomStep"):
					part.disabled = false
		var spot: Vector3 = medals[id]
		var lean := spot.z
		spot.z = 0.0
		var medal := section.get_node(id)
		await place(spot)
		if lean > 0:
			Input.action_press("right")
			await frames(4)
		for second in 2:
			Input.action_press("jump")
			await frames(19)
			Input.action_release("jump")
			await frames(2)
		await frames(50)
		release()
		check(not is_instance_valid(medal) or medal.taken, "%s: %s fica ao alcance de um salto duplo" % [island, id])
	check(Game.medals.size() == 5 and Game.health == 3 and player.health.crystal_guard,
		island + ": cinco medalhas enchem a vida e dão a Casca de Cristal")
	check(Save.data.get_value(Game.level.save_section, "medalhas", 0) == 5, island + " guarda o recorde de medalhas")
	player.health.crystal_guard = false
	await test_comet(island, section)
	world.queue_free()
	await frames(3)
	check(Audio.active_themes.is_empty() and Engine.time_scale == 1.0, island + " limpa temas e tempo ao sair")

func crouch_on(burrow: Area3D) -> void:
	await place(burrow.global_position + Vector3.UP * .05)
	Input.action_press("crouch")
	await frames(60)
	Input.action_release("crouch")
	await frames(6)

func test_burrow(island: String, section: Node) -> void:
	var camera := world.get_node("CameraRig")
	var entry := section.get_node("BurrowIn") as Area3D
	var room := section.get_node("RoomEntry") as Area3D
	var exit := section.get_node("RoomExit") as Area3D
	var out := section.get_node("BurrowOut") as Area3D
	var rest: float = player.visual.position.y
	await place(entry.global_position + Vector3.UP * .05)
	check(player.position.distance_to(entry.global_position) < .3, island + ": passar pela toca sem agachar não entra")
	await crouch_on(entry)
	check(player.global_position.distance_to(room.global_position) < .3 and player.is_physics_processing() and not player.travelling,
		island + ": agachar leva até a sala secreta")
	check(Audio.active_themes == [&"burrow"] and camera.arena_locked, island + ": sala troca a música e fixa a câmera")
	check(absf(player.visual.position.y - rest) < .05, island + ": coelho volta ao tamanho e à altura normais")
	await frames(40)
	check(player.global_position.distance_to(room.global_position) < .3, island + ": chegada não reativa a toca")
	var checkpoint: Vector3 = Game.checkpoint
	player.health.shield = 0.0
	Game.health = 1
	player.hurt(player.position.x + 1.0)
	await frames(45)
	check(player.global_position.distance_to(checkpoint) < .3 and not camera.arena_locked and Audio.active_themes.is_empty(),
		island + ": perder a última vida na sala volta ao checkpoint com câmera e música da fase")
	await crouch_on(entry)
	# Pausing halfway through the trip must hold it.
	await place(exit.global_position + Vector3.UP * .05)
	Input.action_press("crouch")
	await frames(8)
	get_tree().paused = true
	var held := player.global_position
	await frames(50)
	check(player.global_position.is_equal_approx(held) and player.travelling, island + ": pausa segura a viagem")
	get_tree().paused = false
	await frames(60)
	Input.action_release("crouch")
	await frames(6)
	check(player.global_position.distance_to(out.global_position) < .3 and not camera.arena_locked
		and Audio.active_themes.is_empty(), island + ": saída volta à fase, à câmera e à música")
	Input.action_press("right")
	await frames(20)
	Input.action_release("right")
	check(player.global_position.x > out.global_position.x + .5, island + ": jogador anda depois da viagem")

func test_comet(island: String, section: Node) -> void:
	await place(section.get_node("BurrowOut").global_position + Vector3(1.4, .05, 0))
	var spiked := preload("res://enemies/variants/spiked.tscn").instantiate() as Area3D
	spiked.position = player.global_position + Vector3.RIGHT * 6.0
	world.add_child(spiked)
	player.health.shield = 0.0
	player.start_comet()
	check(Audio.active_themes == [&"comet"], island + ": cometa troca a música")
	player.hurt(player.position.x + 1.0)
	check(Game.health == 3, island + ": cometa protege do dano")
	spiked.global_position = player.global_position
	await frames(8)
	check(not is_instance_valid(spiked) or spiked.defeated, island + ": cometa derrota espinhos só de encostar")
	Game.cancel_hit_stop()
	await frames(570)
	check(player.comet_time <= 0.0 and Audio.active_themes.is_empty() and not player.comet_aura.visible,
		island + ": cometa termina e devolve a música")
	player.health.shield = 0.0
	player.hurt(player.position.x + 1.0)
	check(Game.health == 2, island + ": dano volta depois do cometa")
	player.start_comet()
	player.die()
	check(player.comet_time == 0.0 and Audio.active_themes.is_empty(), island + ": cair encerra o cometa")
	await frames(40)
