extends Area3D

const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const FlameModel = preload("res://environment/Aether.glb")

@export var respawn_offset := Vector3(0.20, -0.45, 0)
@export var activated_flame_scale := Vector3.ONE
@export var initial_only := false
var activated := false
@onready var flame := $Flame as Node3D

func _ready() -> void:
	body_entered.connect(_activate)
	RenderWarmup.stage(flame, FlameModel)

func _activate(body: Node3D) -> void:
	if activated or not body.is_in_group("player") or (initial_only and Game.checkpoint.x >= 0.0):
		return
	activated = true
	Game.activate_checkpoint(global_position + respawn_offset, name)
	var glow := create_tween()
	glow.tween_property(flame, "scale", activated_flame_scale, .15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Audio.play(&"checkpoint")
