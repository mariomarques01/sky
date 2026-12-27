extends Area3D

const Sparkles = preload("res://environment/effects/sparkles.gd")

@export var medal_id := ""
var taken := false
var clock := 0.0

func _ready() -> void:
	# The level clears the count when it begins, right after its children are ready.
	Game.register_medal.call_deferred(medal_id)
	body_entered.connect(_touch)

func _process(dt: float) -> void:
	if not taken:
		clock += dt
		$Visual.rotation.y = .5 * sin(clock * 2.1)
		$Visual.position.y = .08 * sin(clock * 2.6)

func _touch(body: Node3D) -> void:
	if taken or not body.is_in_group("player"):
		return
	taken = true
	set_deferred("monitoring", false)
	Game.collect_medal(medal_id)
	var glitter := Sparkles.new()
	glitter.burst_amount = 16
	glitter.tint = Color("#ffc94d")
	glitter.position = position
	get_parent().add_child(glitter)
	var farewell := create_tween()
	farewell.tween_property($Visual, "scale", Vector3.ONE * 1.45, .1)
	farewell.parallel().tween_property($Visual, "rotation:y", TAU, .3)
	farewell.tween_property($Visual, "scale", Vector3.ONE * .02, .18)
	farewell.tween_callback(queue_free)
