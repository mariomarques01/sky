extends Node
@export var speed := 12.5
@export var duration := .20
@export var recharge := .35
var remaining := 0.0
var cooldown := 0.0
var air_available := true
func tick(delta: float, grounded: bool) -> void:
	cooldown = maxf(0,cooldown-delta)
	remaining = 0.0 if remaining <= delta + .000001 else remaining - delta
	if grounded: air_available = true
func launch(grounded: bool) -> bool:
	if remaining > 0 or cooldown > 0 or not air_available:
		return false
	remaining = duration
	cooldown = recharge
	air_available = grounded
	Audio.play(&"dash")
	return true
func reset() -> void:
	remaining = 0
	cooldown = 0
	air_available = true
