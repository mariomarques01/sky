extends Area3D

## Botão do Sol: revela por alguns segundos tudo o que está dentro de `path`.

@export var path: NodePath
@export var duration := 8.0
var remaining := 0.0
var beat := 0
@onready var button := $Visual/Button as Node3D
@onready var echo := get_node(path) as Node3D

func _ready() -> void:
	add_to_group(&"sun_switch")
	set_echo(false)

func _physics_process(dt: float) -> void:
	if Game.is_hit_stopped():
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and body.recovery <= 0.0 and remaining < duration - .5:
			press()
			break
	if remaining <= 0.0:
		return
	remaining = maxf(0.0, remaining - dt)
	var next_beat := ceili(remaining * (4.0 if remaining < 2.0 else 1.0))
	if next_beat != beat:
		beat = next_beat
		Audio.play(&"ui", -10.0 if remaining > 2.0 else -5.0)
	# The path flickers near the end, while its collision stays solid.
	echo.visible = remaining > 2.0 or fposmod(remaining, .25) > .08
	if remaining <= 0.0:
		set_echo(false)
		button.position.y = 0.0

func press() -> void:
	remaining = duration
	beat = ceili(duration)
	button.position.y = -.13
	set_echo(true)
	Audio.play(&"checkpoint", -4.0)
	Audio.vibrate(24)

func set_echo(enabled: bool) -> void:
	echo.visible = enabled
	for part in echo.find_children("*", "CollisionShape3D", true, false):
		part.set_deferred("disabled", not enabled)
