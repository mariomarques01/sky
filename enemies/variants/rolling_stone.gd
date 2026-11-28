extends CharacterBody3D

const ROLL_SPEED := 6.0
var roll_direction := 0.0
var facing: float:
	get: return roll_direction
var can_ricochet := true
var pound_source: CharacterBody3D
var active_attacker: CharacterBody3D
@onready var contact := $Contact as Area3D

func _ready() -> void:
	var player := get_tree().get_first_node_in_group("player") as PhysicsBody3D
	if is_instance_valid(player):
		add_collision_exception_with(player)

func _physics_process(dt: float) -> void:
	if Game.is_hit_stopped():
		return
	for body in contact.get_overlapping_bodies():
		if body != pound_source and body.is_in_group("player"):
			handle_player(body)
	if is_instance_valid(pound_source) and not contact.overlaps_body(pound_source):
		pound_source = null
	if is_instance_valid(active_attacker) and not contact.overlaps_body(active_attacker):
		active_attacker = null

	var was_grounded := is_on_floor()
	velocity.x = roll_direction * ROLL_SPEED
	velocity.y = maxf(velocity.y - 23.0 * dt, -16.0)
	move_and_slide()
	if (was_grounded and not is_on_floor()) or global_position.y < -7.0:
		queue_free()
		return
	if is_zero_approx(roll_direction):
		return

	$Visual.rotate_z(-roll_direction * ROLL_SPEED * dt / .36)
	for index in get_slide_collision_count():
		var collision := get_slide_collision(index)
		if absf(collision.get_normal().x) <= .7:
			continue
		var obstacle := collision.get_collider() as Node
		if is_instance_valid(obstacle) and obstacle.has_method("take_movement_hit"):
			obstacle.take_movement_hit()
		elif can_ricochet:
			roll_direction = -roll_direction
			can_ricochet = false
		else:
			roll_direction = 0.0
		break
	for area in contact.get_overlapping_areas():
		if area.has_method("take_rolling_stone_hit"):
			area.take_rolling_stone_hit(self)

func handle_player(body: CharacterBody3D) -> void:
	var toward_stone := (global_position.x - body.global_position.x) * float(body.facing) >= 0.0
	var punch: bool = toward_stone and body.strike_index in [0, 1] and body.strike_is_active()
	var attack: bool = punch or body.dash.remaining > 0.0 or body.air_move == &"Dive"
	if attack:
		if active_attacker != body:
			active_attacker = body
			roll_direction = signf(body.facing)
			can_ricochet = true
	elif active_attacker == body:
		active_attacker = null
	elif not body.is_striking():
		body.hurt(global_position.x)
