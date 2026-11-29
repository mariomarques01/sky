extends Node
@export var speed := 12.5
@export var duration := .20
@export var recharge := .35
var remaining := 0.0
var cooldown := 0.0
var air_available := 1

func _ready() -> void:
	refill_air()

func capacity() -> int:
	return 2 if Powers.has(&"dash_duplo") else 1

func refill_air() -> void:
	air_available = capacity()

func tick(delta: float, grounded: bool) -> void:
	cooldown = maxf(0, cooldown - delta)
	remaining = 0.0 if remaining <= delta + .000001 else remaining - delta
	if grounded:
		refill_air()

func launch(grounded: bool) -> bool:
	if remaining > 0 or cooldown > 0 or (not grounded and air_available <= 0):
		return false
	remaining = duration
	cooldown = recharge
	if not grounded:
		air_available -= 1
	Audio.play(&"dash")
	return true

func reset() -> void:
	remaining = 0
	cooldown = 0
	refill_air()
