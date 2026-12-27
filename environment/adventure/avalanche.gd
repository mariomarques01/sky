extends Node3D

## Pedregulho que persegue o jogador ao longo de `route` e volta ao início se ele cair.

const RADIUS := 1.15

@export var route: PackedVector2Array
@export var trigger_x := 0.0
@export var finish_x := 0.0
@export var speed := 4.1

var running := false
var finished := false
var delay := 0.0
var fall_speed := 0.0
const RUMBLE := preload("res://audio/sfx/rumble.wav")

@onready var rumble := $Rumble as AudioStreamPlayer
@onready var hitbox := $Hitbox as Area3D
@onready var visual := $Visual as Node3D
@onready var player := get_tree().get_first_node_in_group("player") as CharacterBody3D

func _ready() -> void:
	Audio.setup_loop(rumble, RUMBLE)
	reset()
	if player:
		player.get_node("State").entered.connect(_on_player_state)

func reset() -> void:
	running = false
	finished = false
	fall_speed = 0.0
	rumble.stop()
	position = Vector3(route[0].x, route[0].y + RADIUS, 0)
	reset_physics_interpolation()
	show()

func _on_player_state(state: StringName) -> void:
	# After the finish the road stays open.
	if state == &"Respawn" and Game.checkpoint.x < finish_x:
		reset()

func _physics_process(dt: float) -> void:
	if finished or Game.is_hit_stopped() or not is_instance_valid(player):
		return
	if not running:
		if player.recovery <= 0.0 and player.global_position.x >= trigger_x and player.global_position.x < finish_x:
			running = true
			delay = .55
			Audio.play(&"boss_land")
			rumble.play()
			player.impact.emit()
		return
	if delay > 0.0:
		delay -= dt
		visual.position.x = sin(delay * 70.0) * .05
		return
	visual.position.x = 0.0
	var distance := absf(player.global_position.x - global_position.x)
	rumble.volume_db = lerpf(-3.0, -22.0, clampf(distance / 13.0, 0.0, 1.0))
	# Keep the pressure steady without leaving the screen or cornering the player.
	var gap := player.global_position.x - global_position.x
	var pace := speed * clampf(.72 + gap * .055, .8, 1.35)
	position.x += pace * dt
	visual.rotation.z -= pace * dt / RADIUS
	if position.x >= route[-1].x:
		fall_speed += 20.0 * dt
		position.y -= fall_speed * dt
		if position.y < -8.0:
			finished = true
			rumble.stop()
			hide()
		return
	position.y = move_toward(position.y, height_at(position.x) + RADIUS, 9.0 * dt)
	for body in hitbox.get_overlapping_bodies():
		if body == player:
			player.hurt(global_position.x)
		elif body.has_method("take_roll_hit"):
			body.take_roll_hit()
		elif body.is_in_group(&"surprise_crate"):
			body.take_movement_hit()
	for area in hitbox.get_overlapping_areas():
		if area.has_method("take_crush"):
			area.take_crush()

func height_at(x: float) -> float:
	for index in range(1, route.size()):
		if x <= route[index].x:
			var start := route[index - 1]
			var end := route[index]
			return lerpf(start.y, end.y, inverse_lerp(start.x, end.x, x))
	return route[-1].y
