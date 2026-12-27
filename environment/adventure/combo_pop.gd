extends Label3D

const FONT = preload("res://ui/fonts/title.ttf")

static func show_combo(parent: Node, point: Vector3, chain: int) -> void:
	if chain < 2:
		return
	var pop := new()
	parent.add_child(pop)
	pop.global_position = point + Vector3(0, 1.1, .7)
	pop.text = "x%d" % chain
	pop.modulate = Color("#fff0a8").lerp(Color("#ff7a3c"), clampf((chain - 2) / 4.0, 0.0, 1.0))
	var rise := pop.create_tween().set_ignore_time_scale().set_parallel()
	pop.scale = Vector3.ONE * .4
	rise.tween_property(pop, "scale", Vector3.ONE * (1.0 + .1 * chain), .12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(pop, "position:y", pop.position.y + .85, .7).set_ease(Tween.EASE_OUT)
	rise.tween_property(pop, "modulate:a", 0.0, .25).set_delay(.45)
	rise.tween_property(pop, "outline_modulate:a", 0.0, .25).set_delay(.45)
	rise.chain().tween_callback(pop.queue_free)

## A quick "!" over an enemy that has just noticed the player.
static func show_alert(parent: Node, point: Vector3) -> void:
	var pop := new()
	parent.add_child(pop)
	pop.global_position = point + Vector3(0, 1.45, .7)
	pop.text = "!"
	pop.modulate = Color("#ffd84a")
	pop.outline_modulate = Color("#7a1626")
	pop.font_size = 150
	pop.outline_size = 40
	pop.scale = Vector3.ONE * .2
	var burst := pop.create_tween()
	burst.tween_property(pop, "scale", Vector3.ONE * 1.1, .14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	burst.tween_interval(.34)
	burst.tween_property(pop, "scale", Vector3.ONE * .01, .12).set_ease(Tween.EASE_IN)
	burst.tween_callback(pop.queue_free)

func _init() -> void:
	font = FONT
	font_size = 96
	outline_size = 26
	outline_modulate = Color("#4a2438")
	pixel_size = .006
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
