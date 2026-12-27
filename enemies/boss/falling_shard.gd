extends Node3D

const Sparkles = preload("res://environment/effects/sparkles.gd")
const FALL_TIME := .34
const HEIGHT := 7.0

var warning := .8
var age := 0.0
var landed := false
@onready var mark := $Mark as MeshInstance3D
@onready var beam := $Beam as MeshInstance3D
@onready var mark_material := mark.get_active_material(0) as ShaderMaterial
@onready var beam_material := beam.get_active_material(0) as ShaderMaterial
@onready var shard := $Shard as Node3D
@onready var player := get_tree().get_first_node_in_group("player") as CharacterBody3D

func _ready() -> void:
	shard.position.y = HEIGHT
	shard.hide()

func _physics_process(dt: float) -> void:
	if landed or Game.is_hit_stopped():
		return
	age += dt
	var charge := clampf(age / warning, 0.0, 1.0)
	mark.scale = Vector3.ONE * (lerpf(1.5, 1.0, charge) + .04 * sin(age * 30.0))
	mark_material.set_shader_parameter("charge", charge)
	beam_material.set_shader_parameter("strength", .22 + .38 * charge)
	if age < warning:
		return
	shard.show()
	var fall := clampf((age - warning) / FALL_TIME, 0.0, 1.0)
	shard.position.y = HEIGHT * (1.0 - fall * fall)
	shard.rotation.y = age * 9.0
	beam_material.set_shader_parameter("strength", .95)
	if fall > .55 and is_instance_valid(player) and player.recovery <= 0.0:
		var offset := player.global_position + Vector3.UP * .7 - (global_position + shard.position + Vector3.UP * .5)
		if absf(offset.x) < .55 and absf(offset.y) < 1.0:
			player.hurt(global_position.x)
	if fall >= 1.0:
		landed = true
		Audio.play(&"shard")
		var chips := Sparkles.new()
		chips.tint = Color("#c88bff")
		chips.burst_amount = 14
		chips.position = position + Vector3.UP * .2
		get_parent().add_child(chips)
		queue_free()
