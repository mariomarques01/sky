extends "res://enemies/mushroom/patrol.gd"

const AirMotion = preload("res://player/states/air_motion.gd")

func contact_player(body: CharacterBody3D) -> void:
	if body.is_striking() and body.air_move == AirMotion.Move.GROUND_POUND:
		defeat(body, false)
	elif body.is_spinning() and is_stomp(body):
		attack_target = null
		body.spin_bounce()
	else:
		prepare_attack(body)

func _ready() -> void:
	super._ready()
	add_to_group(&"spiked")
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.ground_pound.connect(on_ground_pound.bind(player))

func on_ground_pound(point: Vector3, player: CharacterBody3D) -> void:
	if player.is_striking() and point.distance_to(global_position) <= 1.45:
		defeat(player, false)
