extends Area3D

enum Effect { WIND_FEATHER, CRYSTAL_SHELL, COMET }
@export var effect: Effect
var taken := false

func _ready() -> void:
	body_entered.connect(_collect)

func _collect(body: Node3D) -> void:
	if taken or not monitoring or not body.is_in_group("player"):
		return
	taken = true
	match effect:
		Effect.WIND_FEATHER:
			body.wind_feather_time = body.WIND_FEATHER_DURATION
			Audio.play(&"wind_feather")
		Effect.CRYSTAL_SHELL:
			body.health.crystal_guard = true
			Audio.play(&"crystal_shell")
		Effect.COMET:
			body.start_comet()
			Audio.play(&"carrot")
	queue_free()
