extends "res://enemies/mushroom/patrol.gd"

const RollingStone = preload("res://enemies/variants/RollingStone.tscn")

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
	var stone := RollingStone.instantiate() as CharacterBody3D
	stone.position = position
	stone.pound_source = player
	get_parent().add_child(stone)
