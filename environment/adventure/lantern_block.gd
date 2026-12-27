extends StaticBody3D

## Lanterna que solta prêmios ao receber uma cabeçada ou um impacto vertical.

const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const COIN := preload("res://environment/Coin.glb")
const SpentColor := Color("#6d6470")

@export_range(1, 12) var coins := 1
@export var prize: PackedScene

var remaining := 0
var spent := false
var bounce: Tween
@onready var visual := $Visual as Node3D
@onready var glow := $Visual/Glow as MeshInstance3D

func _ready() -> void:
	remaining = coins
	add_to_group(&"lantern")
	RenderWarmup.stage(visual, preload("res://environment/adventure/LanternBlock.tscn"))

func take_head_hit(_player: CharacterBody3D) -> void:
	hit(1.0)

func take_ground_pound(_player: CharacterBody3D) -> void:
	hit(-1.0)

func hit(side: float) -> void:
	if spent:
		return
	if bounce:
		bounce.kill()
	visual.position.y = 0.0
	bounce = create_tween()
	bounce.tween_property(visual, "position:y", .24 * side, .07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bounce.tween_property(visual, "position:y", 0.0, .16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if prize:
		spent = true
		release_prize.call_deferred(side)
	else:
		remaining -= 1
		spent = remaining <= 0
		Game.collect(1, false)
		toss_coin(side)
	Audio.play(&"crate", -9.0)
	if spent:
		var dull := (glow.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		dull.albedo_color = SpentColor
		dull.emission_enabled = false
		glow.material_override = dull
		$Visual/Star.hide()

func toss_coin(side: float) -> void:
	var coin := COIN.instantiate() as Node3D
	add_child(coin)
	coin.position = Vector3.UP * .7 * side
	var toss := coin.create_tween()
	toss.tween_property(coin, "position:y", coin.position.y + .95, .18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	toss.parallel().tween_property(coin, "rotation:y", TAU, .34)
	toss.tween_property(coin, "position:y", coin.position.y + .45, .14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	toss.tween_callback(coin.queue_free)

func release_prize(_side: float) -> void:
	var item := prize.instantiate() as Node3D
	item.position = position + Vector3.UP * .95
	get_parent().add_child(item)
