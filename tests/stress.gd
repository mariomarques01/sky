extends Node

## Joga com entradas aleatórias repetíveis e procura estados impossíveis.
## Argumentos opcionais: --seeds=N e --seconds=N.

const LEVELS := [
	["res://worlds/world_01/level_01/World_01_Level_01.tscn", 222.0],
	["res://worlds/world_01/level_02/World_01_Level_02.tscn", 199.0],
]
const ACTIONS := [&"left", &"right", &"jump", &"roll", &"crouch", &"climb"]
var failures := 0
var reported := {}

func option(name: String, fallback: int) -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name):
			return int(argument.get_slice("=", 1))
	return fallback

func report(problem: String, player: CharacterBody3D, run: String) -> void:
	var key := "%s %s" % [problem, run.get_slice(" ", 0)]
	reported[key] = int(reported.get(key, 0)) + 1
	if reported[key] <= 3:
		print("FAIL %s | %s | pos %s vel %s estado %s mov %s câmera %s" % [
			problem, run, player.position, player.velocity, player.states.get("current"), player.air_move, get_viewport().get_camera_3d().position])
	failures += 1

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var seeds := option("seeds", 2)
	var seconds := option("seconds", 14)
	for level_index in LEVELS.size():
		for seed_value in seeds:
			await play(level_index, seed_value, seconds)
	for problem in reported:
		print("TOTAL %s: %d" % [problem, reported[problem]])
	print("PASS teste de estresse sem estados impossíveis" if failures == 0 else "FAIL %d problemas" % failures)
	Audio.stop_all()
	get_tree().quit(mini(failures, 100))

func play(level_index: int, seed_value: int, seconds: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 * level_index + seed_value
	seed(rng.seed)
	var world: Node3D = load(LEVELS[level_index][0]).instantiate()
	world.process_mode = PROCESS_MODE_PAUSABLE
	add_child(world)
	await get_tree().physics_frame
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = world.get_node("CameraRig")
	var beacons: Array[Vector3] = [Game.level.spawn]
	for area in world.find_children("*Checkpoint*", "Area3D", true, false):
		beacons.append(area.global_position + area.respawn_offset)
	for burrow in get_tree().get_nodes_in_group("burrow"):
		if not burrow.room:
			beacons.append(burrow.global_position + Vector3.UP * .05)
	for start in beacons:
		for frame in 90:
			if not player.travelling:
				break
			await get_tree().physics_frame
		# Leaving a fight or a burrow through the usual path resets the Guardian and the camera.
		player.states.enter(&"Death")
		player.states.enter(&"Respawn")
		player.reset_moves()
		player.position = start
		player.velocity = Vector3.ZERO
		player.recovery = 0.0
		player.stun = 0.0
		player.reset_physics_interpolation()
		Game.checkpoint = start
		Game.health = 3
		var run := "ilha%d semente %d x %.0f" % [level_index + 1, seed_value, start.x]
		var stuck := 0
		var slowed := 0
		var embedded := 0
		var respawned := 0
		var anchor := player.position
		for frame in seconds * 60:
			if frame % 7 == 0:
				for action: StringName in ACTIONS:
					var chance: float = {&"right": .72, &"left": .16, &"jump": .5, &"roll": .2, &"crouch": .1, &"climb": .12}[action]
					if rng.randf() < chance:
						Input.action_press(action)
					else:
						Input.action_release(action)
			await get_tree().physics_frame
			if Game.complete:
				Game.complete = false
				get_tree().paused = false
				world.get_node("CanvasLayer").pause_menu.hide()
				break
			if get_tree().paused:
				report("pausa inesperada", player, run)
				get_tree().paused = false
			if not player.position.is_finite() or not player.velocity.is_finite():
				report("valor inválido", player, run)
				break
			if absf(player.position.z) > .02:
				report("saiu do plano", player, run)
			if player.velocity.length() > 24.0:
				report("velocidade impossível", player, run)
			slowed = slowed + 1 if Engine.time_scale < .5 else 0
			if slowed == 40:
				report("tempo preso na pausa de impacto", player, run)
			if Game.health < 0 or Game.health > 3:
				report("vida fora do limite", player, run)
			if player.position.y < Game.level.fall_limit - 2.0 and player.recovery <= 0.0:
				report("queda sem retorno", player, run)
			var free: bool = is_instance_valid(player.pole) or is_instance_valid(player.cannon) \
				or is_instance_valid(player.ledge) or player.recovery > 0.0 or player.capsule_fits(player.position + Vector3.UP * .03) \
				or player.crouched
			embedded = 0 if free else embedded + 1
			if embedded == 45:
				report("preso dentro da geometria", player, run)
			if player.position.distance_to(anchor) > .6:
				anchor = player.position
				stuck = 0
			else:
				stuck += 1
				if stuck == 60 * 9:
					report("sem conseguir sair do lugar", player, run)
			if player.recovery > 0.0 or player.travelling:
				respawned = frame
			var screen := camera.unproject_position(player.global_position + Vector3.UP * .7)
			var view := get_viewport().get_visible_rect().size
			if player.recovery <= 0.0 and frame > 90 and player.velocity.y > -14.0 and player.position.y > maxf(-2.5, Game.checkpoint.y - 4.0) and frame - respawned > 3 and (screen.x < 0 or screen.x > view.x or screen.y < 0 or screen.y > view.y):
				report("fora da tela", player, run)
	for action: StringName in ACTIONS:
		Input.action_release(action)
	Game.cancel_hit_stop()
	world.queue_free()
	await get_tree().physics_frame
