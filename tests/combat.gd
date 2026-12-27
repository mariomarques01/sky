extends Node

## Enemies attack when the player comes close, and corners never stop a jump.
const PLAYER := preload("res://player/player.tscn")
const KINDS := {
	"rastejante": preload("res://enemies/mushroom/Mushroom.tscn"),
	"espinhos": preload("res://enemies/variants/spiked.tscn"),
	"casco": preload("res://enemies/variants/StoneShell.tscn"),
	"voador": preload("res://enemies/variants/flyer.tscn"),
}
var failures := 0
var player: CharacterBody3D
var stage: Node3D

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func frames(count: int) -> void:
	for frame in count:
		await get_tree().physics_frame

func block(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = center
	stage.add_child(body)

func set_stage(start: Vector3) -> void:
	for action in ["left", "right", "jump"]:
		Input.action_release(action)
	if is_instance_valid(stage):
		stage.free()
	stage = Node3D.new()
	add_child(stage)
	Game.begin()
	player = PLAYER.instantiate()
	player.position = start
	stage.add_child(player)

func spawn(kind: String, at: Vector3) -> Area3D:
	var enemy: Area3D = KINDS[kind].instantiate()
	enemy.position = at
	if "limits" in enemy:
		enemy.limits = Vector2(at.x - 1.5, at.x + 1.5)
	stage.add_child(enemy)
	return enemy

func watch(enemy: Area3D, limit: int) -> Dictionary:
	var seen := {"windup": 0, "leaped": false, "rested": false, "lowest": INF, "far": 0.0}
	var start := enemy.position
	for frame in limit:
		await frames(1)
		if not is_instance_valid(enemy):
			break
		seen.windup += int(enemy.mood == enemy.Mood.WINDUP and not seen.leaped)
		seen.leaped = seen.leaped or enemy.mood == enemy.Mood.POUNCE
		seen.rested = seen.rested or enemy.mood == enemy.Mood.REST
		seen.lowest = minf(seen.lowest, enemy.position.y)
		seen.far = maxf(seen.far, absf(enemy.position.x - start.x))
	return seen

func check_attacks() -> void:
	for kind: String in KINDS:
		var flies := kind == "voador"
		set_stage(Vector3(0, .1, 0))
		block(Vector3(0, -.5, 0), Vector3(40, 1, 4))
		await frames(10)
		var enemy := spawn(kind, Vector3(3.4, 1.8 if flies else 0.0, 0))
		var seen := await watch(enemy, 170)
		check(seen.windup >= 18, "%s avisa antes do bote (%d quadros)" % [kind, seen.windup])
		check(seen.leaped and seen.rested, "%s dá o bote e abre a guarda" % kind)
		check(Game.health < 3, "%s acerta quem fica parado" % kind)
		check(player.global_position.y > -.5 and (flies or seen.lowest > -.1), "%s não atravessa o chão" % kind)

	set_stage(Vector3(0, .1, 0))
	block(Vector3(0, -.5, 0), Vector3(40, 1, 4))
	await frames(10)
	var fair := spawn("rastejante", Vector3(1.9, 0, 0))
	for frame in 120:
		if fair.mood == fair.Mood.POUNCE:
			break
		await frames(1)
	player.position = fair.position + Vector3(0, 1.4, 0)
	player.velocity = Vector3(0, -4, 0)
	await frames(12)
	check(Game.health == 3 and (not is_instance_valid(fair) or fair.defeated), "pisão vence o bote")

	# A gap between both: the enemy leaps up to the edge and stays on its side.
	set_stage(Vector3(0, .1, 0))
	block(Vector3(-4, -.5, 0), Vector3(9, 1, 4))
	block(Vector3(7, -.5, 0), Vector3(10.4, 1, 4))
	await frames(10)
	var careful := spawn("rastejante", Vector3(2.6, 0, 0))
	var seen := await watch(careful, 200)
	check(is_instance_valid(careful) and seen.lowest > -.05 and careful.position.x > 1.8, "bote respeita a beirada")

func check_corners() -> void:
	# Heights from a bare miss above the feet up to the reach of the hands.
	for height: float in [2.2, 2.5, 2.8, 3.0]:
		set_stage(Vector3(-2.4, .1, 0))
		block(Vector3(0, -.5, 0), Vector3(12, 1, 4))
		block(Vector3(4.0, height * .5, 0), Vector3(6.0, height, 4))
		await frames(10)
		Input.action_press("right")
		await frames(24)
		Input.action_press("jump")
		await frames(14)
		Input.action_release("jump")
		await frames(2)
		Input.action_press("jump")
		var reached := false
		for frame in 110:
			await frames(1)
			reached = reached or (player.is_on_floor() and player.position.y > height - .1)
			if reached:
				break
		check(reached, "quina a %.1f m: o coelho se segura e segue (x %.2f, y %.2f)" % [height, player.position.x, player.position.y])
		await frames(8)
		check(player.velocity.x > 2.0, "quina a %.1f m: a corrida continua (%.1f m/s)" % [height, player.velocity.x])

	# Jumps that arrive short, beside the wall or with a light touch on the stick.
	var missed := PackedStringArray()
	var tried := 0
	for gap: float in [.05, .5, 1.2]:
		for height: float in [1.5, 1.9, 2.3, 2.7]:
			for strength: float in [.35, 1.0]:
				if gap > 1.0 and height < 2.2 and strength < .5:
					continue # At 1.6 m/s a single jump lands before it gets to the wall.
				tried += 1
				if not await reaches_top(gap, height, strength):
					missed.append("vão %.2f altura %.1f força %.2f" % [gap, height, strength])
	check(missed.is_empty(), "pulos curtos também se seguram na quina (%d de %d falham) %s" % [missed.size(), tried, "; ".join(missed)])

	set_stage(Vector3(0, .1, 0))
	block(Vector3(0, -.5, 0), Vector3(12, 1, 4))
	block(Vector3(1.34, 2.3, 0), Vector3(2.0, .6, 4))
	await frames(10)
	Input.action_press("jump")
	var peak := 0.0
	for frame in 40:
		await frames(1)
		peak = maxf(peak, player.position.y)
	check(peak > 1.2, "quina no teto desvia o pulo em vez de cortá-lo (%.2f m)" % peak)

## One jump up beside a wall, with a second one near the top when the wall needs it.
func reaches_top(gap: float, height: float, strength: float) -> bool:
	set_stage(Vector3(1.0 - .3 - gap, .1, 0))
	block(Vector3(0, -.5, 0), Vector3(12, 1, 4))
	block(Vector3(4.0, height * .5, 0), Vector3(6.0, height, 4))
	await frames(8)
	Input.action_press("jump")
	for frame in 100:
		if frame == (0 if gap > 1.0 else 16):
			Input.action_press("right", strength)
		if height > 2.2 and frame == 18:
			Input.action_release("jump")
		if height > 2.2 and frame == 20:
			Input.action_press("jump")
		await frames(1)
		if player.is_on_floor() and player.position.y > height - .1:
			return true
	return false

func _ready() -> void:
	await check_attacks()
	await check_corners()
	stage.free()
	print("COMBAT %d falhas" % failures)
	get_tree().quit(failures)
