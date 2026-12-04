extends Node3D

const AirMotion = preload("res://player/states/air_motion.gd")

const Carrot = preload("res://collectibles/GoldenCarrot.tscn")
const Crystal = preload("res://collectibles/Sunstone.tscn")
@onready var player := $Player as CharacterBody3D
var failures := 0

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ") + label)
	if not condition:
		failures += 1

func frames(count: int) -> void:
	for frame in count:
		await get_tree().physics_frame

func add_carrot(power: StringName) -> Area3D:
	var carrot := Carrot.instantiate() as Area3D
	carrot.power = power
	carrot.persistent_id = "test_%s" % power
	carrot.position = player.position + Vector3.UP * .5
	add_child(carrot)
	return carrot

func press_jump() -> void:
	Input.action_press("jump")
	await frames(2)
	Input.action_release("jump")
	await frames(3)

func test_air_powers() -> void:
	player.position = Vector3(0, 65, 0)
	player.velocity = Vector3(0, -5, 0)
	await frames(2)
	player.jumps = 3
	player.coyote = 0.0
	Input.action_press("jump")
	await frames(8)
	check(player.gliding and is_equal_approx(player.velocity.y, -2.2), "Orelhas limitam a queda")
	await frames(128)
	check(player.gliding and player.glide_time > 0.0, "planeio ainda ativo antes do limite")
	await frames(20)
	check(player.glide_time == 0.0 and not player.gliding and player.velocity.y < -2.2,
		"planeio se esgota em 2,5 s no mesmo salto")
	Input.action_release("jump")
	player.position = Vector3(0, .03, 0)
	player.velocity = Vector3.ZERO
	await frames(8)
	check(is_equal_approx(player.glide_time, 2.5), "pouso recarrega o planeio")

	await press_jump()
	await press_jump()
	Input.action_press("jump")
	await frames(2)
	check(player.jumps == 3 and player.air_move == AirMotion.Move.GOLDEN_JUMP
		and absf(player.velocity.y - player.jump_speed * 1.1) < 1.0,
		"terceiro salto aplica o impulso dourado uma vez")
	Input.action_release("jump")
	await frames(3)
	await press_jump()
	check(player.jumps == 3 and player.velocity.y < player.jump_speed * .9, "quarto salto não dispara")

func test_magnet() -> void:
	player.position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.3, 2, 2)
	collision.shape = box
	wall.add_child(collision)
	wall.position = Vector3(-1.2, .8, 0)
	add_child(wall)

	var nearby := Crystal.instantiate() as Area3D
	nearby.position = Vector3(2.5, .55, 0)
	add_child(nearby)
	var unique := Crystal.instantiate() as Area3D
	unique.position = Vector3(2.5, .55, 0)
	unique.persistent_id = "test_unique_magnet"
	add_child(unique)
	var blocked := Crystal.instantiate() as Area3D
	blocked.position = Vector3(-2.5, .55, 0)
	add_child(blocked)
	await frames(12)
	check(nearby.position.x < 2.2, "ímã atrai cristal comum a 2,5 unidades")
	check(is_equal_approx(unique.position.x, 2.5), "ímã ignora tesouro único")
	check(is_equal_approx(blocked.position.x, -2.5), "ímã não puxa cristal através da parede")

func _ready() -> void:
	check(Powers.unlocked.is_empty(), "partida de teste começa sem poderes")
	var room := preload("res://environment/movement/SecretBurrow.tscn").instantiate()
	room.position = Vector3(45, 0, 0)
	add_child(room)
	var soil := room.get_node("Entrance")
	soil.take_ground_pound(player)
	check(not soil.opened, "terra macia resiste antes de conquistar Escavar")
	for power in Powers.DETAILS:
		var carrot := add_carrot(power)
		await frames(22)
		check(Powers.has(power) and not is_instance_valid(carrot), "%s concedido por coleta real" % power)
		check(player.get_node("Visual").celebrating_power == power, "coleta anima a conquista de %s" % power)

	await frames(60)
	check(player.get_node("Visual").power_aura.visible, "aura permanece durante a celebração")
	await frames(45)
	check(player.get_node("Visual").celebrating_power == &"", "animação devolve a pose normal")
	soil.take_ground_pound(player)
	await frames(2)
	check(soil.opened and soil.get_node("Collision").disabled, "Escavar abre a entrada da Toca Secreta")
	await test_air_powers()
	await test_magnet()
	Game.begin()
	await frames(2)
	check(Powers.unlocked.is_empty() and Powers.collected_carrots.is_empty()
		and not player.magnet.monitoring,
		"nova partida limpa poderes, coleta, ímã")
	Input.action_press("crouch")
	var carrot := add_carrot(&"orelhas")
	await frames(22)
	Input.action_release("crouch")
	check(not is_instance_valid(carrot) and Powers.reserved_power == &"orelhas" and not Powers.has(&"orelhas"),
		"coletar agachado guarda a cenoura sem ativar o poder")
	check(Powers.use_reserve() == &"orelhas" and Powers.has(&"orelhas") and Powers.reserved_power == &"",
		"usar a reserva concede o poder e libera o slot")

	Powers.grant(&"ima_cristal")
	Powers.store(&"salto_dourado")
	player.health.shield = 0.0
	player.health.hit()
	check(Game.health == 2 and Powers.has(&"ima_cristal"), "configuração padrão perde coração e mantém poderes")
	check(Powers.lose_latest() and not Powers.has(&"ima_cristal") and Powers.has(&"orelhas"),
		"perde o último poder ativo, preservando o primeiro")
	await frames(2)
	check(not player.magnet.monitoring and Powers.reserved_power == &"salto_dourado",
		"perder o ímã desliga a atração e conserva a reserva")

	Audio.stop_all()
	get_tree().quit(failures)
