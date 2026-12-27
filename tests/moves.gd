extends Node

## Sprint, spin, kicked shells and enemy chains.
const PLAYER := preload("res://player/player.tscn")
const AirMotion := preload("res://player/states/air_motion.gd")
const CRAWLER := preload("res://enemies/mushroom/Mushroom.tscn")
const SPIKED := preload("res://enemies/variants/spiked.tscn")
const SHELL := preload("res://enemies/variants/StoneShell.tscn")
const Pad := preload("res://ui/touch_pad.gd")
var failures := 0
var player: CharacterBody3D
var stage: Node3D
var rewards := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func frames(count: int) -> void:
	for frame in count:
		await get_tree().physics_frame

func until(done: Callable, limit := 120) -> bool:
	for frame in limit:
		if done.call():
			return true
		await frames(1)
	return done.call()

func block(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = center
	stage.add_child(body)

func set_stage(start: Vector3) -> void:
	for action in ["left", "right", "jump", "roll", "crouch"]:
		Input.action_release(action)
	if is_instance_valid(stage):
		stage.free()
	stage = Node3D.new()
	add_child(stage)
	Game.begin()
	block(Vector3(0, -.5, 0), Vector3(120, 1, 6))
	player = PLAYER.instantiate()
	player.position = start
	stage.add_child(player)
	await frames(8)

func still(scene: PackedScene, at: Vector3) -> Area3D:
	var enemy := scene.instantiate() as Area3D
	enemy.position = at
	enemy.limits = Vector2(at.x - .1, at.x + .1)
	enemy.speed = 0.0
	stage.add_child(enemy)
	return enemy

func tap(action: StringName) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)

func jump_peak() -> float:
	Input.action_press("jump")
	var top := 0.0
	for frame in 60:
		await frames(1)
		top = maxf(top, player.position.y)
	Input.action_release("jump")
	return top

func _ready() -> void:
	Game.chain_reward.connect(func(_healed: bool) -> void: rewards += 1)
	await check_sprint()
	await check_spin()
	await check_shell()
	await check_chain()
	await check_thumb()
	print("MOVES failures=%d" % failures)
	get_tree().quit(int(failures > 0))

func check_sprint() -> void:
	await set_stage(Vector3(-50, .1, 0))
	Input.action_press("right")
	await frames(50)
	check(is_equal_approx(player.velocity.x, player.run_speed), "correr sem segurar o rolo mantém a velocidade de corrida")
	var walk_jump := await jump_peak()
	await until(func() -> bool: return player.is_on_floor())
	await frames(30)
	Input.action_press("roll")
	await frames(3)
	check(player.is_rolling() and not player.sprinting, "apertar o rolo continua começando pelo rolo")
	await until(func() -> bool: return player.sprinting, 150)
	await frames(20)
	check(player.sprinting and is_equal_approx(player.velocity.x, player.SPRINT_SPEED), "segurar o rolo emenda na disparada")
	var sprint_jump := await jump_peak()
	check(sprint_jump > walk_jump * 1.1, "salto da disparada sobe mais (%.2f contra %.2f)" % [sprint_jump, walk_jump])
	Input.action_release("roll")
	await until(func() -> bool: return player.is_on_floor())
	await frames(40)
	check(not player.sprinting and is_equal_approx(player.velocity.x, player.run_speed), "soltar o rolo volta à corrida")
	Input.action_press("roll")
	await until(func() -> bool: return player.sprinting, 150)
	Input.action_release("right")
	Input.action_press("left")
	await frames(3)
	check(not player.sprinting, "virar encerra a disparada")

func check_spin() -> void:
	await set_stage(Vector3(0, .1, 0))
	Input.action_press("jump")
	await frames(18)
	Input.action_release("jump")
	var falling: float = player.velocity.y
	await tap(&"roll")
	check(player.is_spinning() and player.velocity.y > falling, "rolo no ar vira um giro com leve impulso")
	await frames(10)
	player.velocity.y = -1.0
	var before: float = player.velocity.y
	await tap(&"roll")
	check(player.velocity.y < before, "só um giro por salto")
	await until(func() -> bool: return player.is_on_floor())
	await frames(2)
	check(player.air_move == AirMotion.Move.NONE and player.spin_ready, "pousar devolve o giro")

	for spinning in [true, false]:
		await set_stage(Vector3(0, .1, 0))
		var spiked := still(SPIKED, Vector3(6, 0, 0))
		player.position = spiked.position + Vector3.UP * 2.2
		player.velocity = Vector3(0, -2, 0)
		if spinning:
			player.air_move = AirMotion.Move.SPIN
		player.health.shield = 0.0
		var top := 0.0
		for frame in 45:
			await frames(1)
			if player.velocity.y > 0.0:
				top = maxf(top, player.position.y)
		if spinning:
			check(Game.health == 3 and top > 1.2 and is_instance_valid(spiked) and not spiked.defeated,
				"giro quica nos espinhos sem se ferir")
		else:
			check(Game.health == 2, "sem o giro os espinhos ferem")

	await set_stage(Vector3(0, .9, 0))
	player.position.y = .5
	player.velocity = Vector3(0, -5, 0)
	await frames(1)
	await tap(&"roll")
	await frames(3)
	check(not player.is_spinning() and player.is_rolling(), "rolo apertado rente ao chão ainda rola ao pousar")

func check_shell() -> void:
	await set_stage(Vector3(-4, .1, 0))
	block(Vector3(14, 1, 0), Vector3(1, 3, 4))
	var shell := still(SHELL, Vector3(0, 0, 0))
	var line: Array[Area3D] = []
	for index in 3:
		line.append(still(CRAWLER, Vector3(4 + index * 2.2, 0, 0)))
	player.position = Vector3(0, 2.0, 0)
	player.velocity = Vector3(0, -2, 0)
	check(await until(func() -> bool: return shell.tucked > 0.0), "pisão fecha o casco")
	check(Game.health == 3 and player.velocity.y > 0.0, "pisar no casco quica sem dano")
	await frames(3)
	check(not shell.defeated, "o mesmo salto não chuta o casco")
	player.position = Vector3(-2.5, .1, 0)
	player.velocity = Vector3.ZERO
	await frames(4)
	Input.action_press("right")
	check(await until(func() -> bool: return shell.defeated, 60), "encostar no casco fechado chuta")
	Input.action_release("right")
	await frames(2)
	var stone := stage.get_node_or_null("RollingStone") as CharacterBody3D
	check(is_instance_valid(stone) and stone.roll_direction > 0.0 and Game.health == 3, "casco sai rolando para longe do jogador")
	if not is_instance_valid(stone):
		return
	await frames(66)
	check(line.all(func(enemy: Variant) -> bool: return not is_instance_valid(enemy) or enemy.defeated) and stone.chain == 3,
		"casco derruba os três inimigos em sequência")
	player.health.shield = 0.0
	check(await until(func() -> bool: return stone.roll_direction < 0.0), "casco ricocheteia na parede")
	check(await until(func() -> bool: return Game.health == 2, 160), "casco que volta fere o jogador")
	await set_stage(Vector3(-4, .1, 0))
	stone = preload("res://enemies/variants/RollingStone.tscn").instantiate()
	stone.position = Vector3(0, .1, 0)
	stage.add_child(stone)
	stone.roll_direction = -1.0
	player.position = Vector3(-1.2, 1.9, 0)
	player.velocity = Vector3(0, -3, 0)
	check(await until(func() -> bool: return is_zero_approx(stone.roll_direction), 40) and Game.health == 3,
		"pisar no casco em movimento o faz parar")

func check_chain() -> void:
	await set_stage(Vector3(0, .1, 0))
	Game.health = 2
	rewards = 0
	player.position.y = 6.0
	for step in 7:
		player.stomp_enemy(false)
		check(rewards == int(step >= 4), "pisão %d da sequência: prêmio %d" % [step + 1, int(step >= 4)])
	check(Game.health == 3, "cinco inimigos no ar valem um coração")

func check_thumb() -> void:
	await set_stage(Vector3(0, .1, 0))
	var pad := Pad.new()
	add_child(pad)
	pad.size = Vector2(1280, 590)
	pad.layout()
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.position = pad.roll_center
	touch.pressed = true
	pad.handle_touch(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = pad.jump_center
	pad.handle_touch(drag)
	check(Input.is_action_pressed("roll") and Input.is_action_pressed("jump"), "polegar desliza do rolo ao pulo sem soltar a disparada")
	drag.position = pad.roll_center
	pad.handle_touch(drag)
	check(Input.is_action_pressed("roll") and not Input.is_action_pressed("jump"), "voltar ao rolo solta só o pulo")
	touch.pressed = false
	pad.handle_touch(touch)
	check(not Input.is_action_pressed("roll") and not Input.is_action_pressed("jump"), "tirar o dedo solta tudo")
	pad.queue_free()
