extends RigidBody3D

var age := 0.0
var source_cannon: Area3D
var grazed := false
var graze_player: CharacterBody3D
var pass_over_center := false
var pass_with_contact := false
@onready var graze := $Graze as Area3D
@onready var contact := $Contact as Area3D

func _ready() -> void:
	graze.global_position = global_position + Vector3.UP * 1.2

func _physics_process(dt: float) -> void:
	age += dt
	if age >= 9 or global_position.y < -6:
		queue_free()
		return
	for body in contact.get_overlapping_bodies():
		if not body.is_in_group("player"):
			continue
		if is_instance_valid(source_cannon) and body.cannon == source_cannon:
			continue
		if body.is_striking() and body.strike_is_active() and body.strike_index < 2:
			queue_free()
			return
		body.hurt(global_position.x)
	if not grazed:
		graze.global_position = global_position + Vector3.UP * 1.2
		update_graze()

func update_graze() -> void:
	if is_instance_valid(graze_player) and not graze.overlaps_body(graze_player):
		if pass_over_center and not pass_with_contact and not contact.overlaps_body(graze_player) and graze_player.stun <= 0.0:
			grazed = true
			graze.set_deferred("monitoring", false)
			Game.collect(0)
			Audio.play(&"barrel_graze")
		graze_player = null
	if grazed:
		return
	if not is_instance_valid(graze_player):
		for body in graze.get_overlapping_bodies():
			if body.is_in_group("player"):
				graze_player = body
				pass_over_center = false
				pass_with_contact = false
				break
	if not is_instance_valid(graze_player):
		return
	pass_with_contact = pass_with_contact or contact.overlaps_body(graze_player) or graze_player.stun > 0.0
	var offset := graze_player.global_position - global_position
	if not graze_player.is_on_floor() and offset.y > .53 and absf(offset.x) < .42:
		pass_over_center = true
