extends Area3D

const NEUTRAL_TEXTURE = preload("res://collectibles/models/carrot_neutral.jpg")
const Sparkles = preload("res://environment/effects/sparkles.gd")

@export var power: StringName
@export var persistent_id: String
var taken := false
var idle_time := 0.0
var glow: CPUParticles3D

func _enter_tree() -> void:
	add_to_group("golden_carrot")

func _ready() -> void:
	if persistent_id.is_empty() or not Powers.DETAILS.has(power):
		queue_free()
		return
	var tint: Color = Powers.COLORS[power]
	var aura_material := $Aura.get_active_material(0) as StandardMaterial3D
	aura_material.albedo_color = tint
	if power != &"salto_dourado":
		for mesh: MeshInstance3D in $Visual/Model.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface).duplicate() as StandardMaterial3D
				material.albedo_texture = NEUTRAL_TEXTURE
				material.albedo_color = tint
				material.emission_texture = NEUTRAL_TEXTURE
				material.emission = tint
				mesh.set_surface_override_material(surface, material)
	glow = Sparkles.new()
	glow.continuous = true
	glow.continuous_amount = 1 if int(Save.data.get_value("video", "perfil", 1)) == 0 else 4
	glow.tint = Powers.COLORS[power]
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	$Visual.add_child(glow)
	body_entered.connect(collect)

func apply_quality(low: bool) -> void:
	if is_instance_valid(glow):
		glow.amount = 1 if low else 4

func _process(dt: float) -> void:
	if not taken:
		idle_time += dt
		$Visual.rotation.y += dt * 1.35
		$Visual.position.y = sin(idle_time * 2.5) * .09
		$Aura.position.y = $Visual.position.y + .14
		$Aura.scale = Vector3.ONE * (1.0 + .055 * sin(idle_time * 3.0))

func collect(body: Node3D) -> void:
	if taken or not body.is_in_group("player") or not Powers.claim_carrot(persistent_id):
		return
	taken = true
	set_deferred("monitoring", false)
	var stored := Input.is_action_pressed("crouch") and Powers.store(power)
	glow.emitting = false
	Audio.play(&"carrot")
	if not stored:
		Powers.grant(power)
		body.get_node("Visual").celebrate_power(power)
		Powers.carrot_eaten.emit(power)
	var sparks := Sparkles.new()
	sparks.burst_amount = 5 if int(Save.data.get_value("video", "perfil", 1)) == 0 else 12
	sparks.tint = Powers.COLORS[power]
	sparks.position = position
	get_parent().add_child(sparks)
	var bite := create_tween()
	bite.tween_property($Visual, "scale", Vector3(1.18, .76, 1.18), .08)
	bite.tween_property($Visual, "scale", Vector3.ZERO, .14)
	bite.parallel().tween_property($Aura, "scale", Vector3.ZERO, .14)
	bite.tween_callback(queue_free)
