extends "res://enemies/mushroom/patrol.gd"

const RollingStone = preload("res://enemies/variants/RollingStone.tscn")

var stone: CharacterBody3D

func _ready() -> void:
	super._ready()
	stone = RollingStone.instantiate() as CharacterBody3D
	stone.process_mode = Node.PROCESS_MODE_DISABLED
	stone.hide()
	stone.get_node("Contact").monitoring = false
	add_child(stone)
	RenderWarmup.stage(stone.get_node("Visual"), RollingStone)

func contact_player(body: CharacterBody3D) -> void:
	prepare_attack(body)

func take_ground_pound(player: CharacterBody3D) -> void:
	if defeated:
		return
	defeated = true
	hide()
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	Game.collect(1)
	spawn_stone.call_deferred(player)

func spawn_stone(player: CharacterBody3D) -> void:
	stone.reparent(get_parent())
	stone.position = position
	stone.reset_physics_interpolation()
	stone.pound_source = player
	stone.get_node("Contact").monitoring = true
	stone.process_mode = Node.PROCESS_MODE_INHERIT
	stone.show()
