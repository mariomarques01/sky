extends CharacterBody3D

## Kicked by a touch, it bowls over every enemy ahead and bounces off the walls.
const AirMotion = preload("res://player/states/air_motion.gd")
const ComboPop = preload("res://environment/adventure/combo_pop.gd")
const ROLL_SPEED := 7.4
const BOUNCES := 3
const KICK_GUARD := .35
const CHAIN_REWARD := 5

var roll_direction := 0.0
var facing: float:
	get: return roll_direction
var bounces_left := BOUNCES
var chain := 0
var kick_guard := 0.0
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
	kick_guard = maxf(0.0, kick_guard - dt)
	for body in contact.get_overlapping_bodies():
		if body != pound_source and body.is_in_group("player"):
			handle_player(body)
	if is_instance_valid(pound_source) and not contact.overlaps_body(pound_source):
		pound_source = null
	if is_instance_valid(active_attacker) and not contact.overlaps_body(active_attacker):
		active_attacker = null

	velocity.x = roll_direction * ROLL_SPEED
	velocity.y = maxf(velocity.y - 23.0 * dt, -16.0)
	move_and_slide()
	if global_position.y < -7.0 or global_position.y < Game.level.fall_limit:
		queue_free()
		return
	if is_zero_approx(roll_direction):
		return

	$Visual.rotate_z(-roll_direction * ROLL_SPEED * dt / .432)
	for index in get_slide_collision_count():
		var collision := get_slide_collision(index)
		if absf(collision.get_normal().x) <= .7:
			continue
		var obstacle := collision.get_collider() as Node
		if is_instance_valid(obstacle) and obstacle.has_method("take_movement_hit"):
			obstacle.take_movement_hit()
			break
		if is_instance_valid(obstacle) and obstacle.has_method("take_head_hit"):
			obstacle.take_head_hit(null)
		Audio.play_near(&"kick", global_position, -6.0)
		bounces_left -= 1
		roll_direction = -roll_direction if bounces_left >= 0 else 0.0
		break
	for area in contact.get_overlapping_areas():
		if area.has_method("take_rolling_stone_hit"):
			area.take_rolling_stone_hit(self)

func handle_player(body: CharacterBody3D) -> void:
	var toward_stone := (global_position.x - body.global_position.x) * float(body.facing) >= 0.0
	if toward_stone and body.is_rolling():
		if active_attacker != body:
			active_attacker = body
			kick(body)
		return
	if active_attacker == body:
		active_attacker = null
		return
	if kick_guard > 0.0 or body.spin_guard > 0.0:
		return
	if is_zero_approx(roll_direction):
		if body.air_move != AirMotion.Move.GROUND_POUND:
			kick(body)
	elif body.velocity.y < 0.0 and body.global_position.y > global_position.y + .6:
		# A stomp stops the stone, ready for another kick.
		roll_direction = 0.0
		pound_source = body
		body.bounce()
		Audio.play(&"stomp")
	elif not body.is_striking() and (body.global_position.x - global_position.x) * roll_direction > 0.0:
		body.hurt(global_position.x)

func kick(body: CharacterBody3D) -> void:
	var away := signf(global_position.x - body.global_position.x)
	roll_direction = signf(body.facing) if body.is_rolling() or is_zero_approx(away) else away
	bounces_left = BOUNCES
	chain = 0
	kick_guard = KICK_GUARD
	body.impact.emit()
	Audio.play(&"kick")
	Audio.vibrate(22)

## Every enemy on the way is worth more than the last one.
func register_hit(point: Vector3) -> void:
	var before := chain
	chain = mini(chain + 1, CHAIN_REWARD)
	ComboPop.show_combo(get_parent(), point, chain)
	Audio.play_near(&"stomp", point, -3.0, chain - 1)
	if before < CHAIN_REWARD and chain == CHAIN_REWARD:
		Game.grant_chain_reward()
