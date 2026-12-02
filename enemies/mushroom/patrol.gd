extends Area3D
const Spores = preload("res://environment/effects/sparkles.gd")
const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const ANTICIPATION := .15
const CRAWLER_MODEL := preload("res://enemies/mushroom/GrumpyGloop.glb")
const BLINK_SHADER := preload("res://enemies/mushroom/slime_blink.gdshader")

@export var limits := Vector2(11.0,15.2)
@export var speed := 1.1
@export var roll_vulnerable := false
@export var spore_tint := Color("#ffca83")
@export var blink_eye := Vector4(0.24, 0.025, 0.16, 0.165)
@export var blink_color := Color("#920dcc")
var direction := -1
var clock := 0.0
var defeated := false
var turn_remaining := 0.0
var attack_remaining := 0.0
var defeat_particles: CPUParticles3D
var attack_target: CharacterBody3D
var blink_material: ShaderMaterial
var blink_time := 0.0
@onready var visual := $Visual as Node3D
@onready var visual_scale := visual.scale

func _ready() -> void:
	if roll_vulnerable:
		add_to_group(&"crawler")
		var model := CRAWLER_MODEL.instantiate() as Node3D
		# Fit the supplied mesh to the original footprint and put its base on the ground.
		model.scale = Vector3.ONE * .624
		model.position.y = .3612
		visual.add_child(model)
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.lod_bias = .5
		RenderWarmup.stage(model, CRAWLER_MODEL)
	if blink_eye.z > 0.0:
		blink_material = ShaderMaterial.new()
		blink_material.shader = BLINK_SHADER
		blink_material.set_shader_parameter("eye", blink_eye)
		blink_material.set_shader_parameter("lid_color", blink_color)
		blink_time = fposmod(global_position.x * 0.73, 3.2)
		for mesh: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = blink_material
	var spores := Spores.new()
	spores.autoplay = false
	spores.burst_amount = 8
	spores.tint = spore_tint
	spores.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spores.hide()
	add_child(spores)
	defeat_particles = spores
	RenderWarmup.stage(spores, Spores)

func _physics_process(dt: float) -> void:
	if defeated or Game.is_hit_stopped():
		return
	if blink_material:
		var was_blinking := blink_time > 3.2
		blink_time = fposmod(blink_time + dt, 3.44)
		if was_blinking or blink_time > 3.2:
			var closure := clampf(1.0 - absf(blink_time - 3.32) / 0.105, 0.0, 1.0)
			blink_material.set_shader_parameter("closure", minf(1.0, closure * 1.35))
	clock += dt
	advance_patrol(dt)
	var previous_target := attack_target
	for body: Node3D in get_overlapping_bodies():
		if body.is_in_group("player"):
			if body.is_rolling():
				if roll_vulnerable:
					take_roll_hit(body)
				else:
					prepare_attack(body)
			else:
				contact_player(body)
			if defeated:
				return
	if is_instance_valid(attack_target):
		if not overlaps_body(attack_target):
			attack_target = null
		elif attack_target == previous_target:
			attack_remaining = maxf(0.0, attack_remaining - dt)
			if attack_remaining <= .0001:
				attack_target.hurt(global_position.x)
				attack_target = null

	var attack_cue := 1.0 - attack_remaining / ANTICIPATION if is_instance_valid(attack_target) else 0.0
	var cue := maxf(turn_cue(), attack_cue)
	visual.scale = visual_scale * Vector3(1.0 + .10 * cue, 1.0 - .20 * cue, 1.0 + .10 * cue)

func advance_patrol(dt: float) -> void:
	var edge := $Edge as RayCast3D
	if turn_remaining > 0.0:
		turn_remaining = maxf(0.0, turn_remaining - dt)
		if turn_remaining <= .0001:
			turn_remaining = 0.0
			direction = -direction
			edge.position.x = direction * .42
	else:
		var limit := limits.x if direction < 0 else limits.y
		if not edge.is_colliding() or (limit - position.x) * direction <= 0:
			turn_remaining = ANTICIPATION
		else:
			position.x = move_toward(position.x, limit, speed * dt)
			if position.x == limit:
				turn_remaining = ANTICIPATION
	visual.position.y = absf(sin(clock * 6)) * .07
	visual.rotation.z = sin(clock * 6) * .065

func turn_cue() -> float:
	return 1.0 - turn_remaining / ANTICIPATION if turn_remaining > 0.0 else 0.0

func prepare_attack(body: CharacterBody3D) -> void:
	if not is_instance_valid(attack_target) or not overlaps_body(attack_target):
		attack_target = body
		attack_remaining = ANTICIPATION

func is_stomp(body: CharacterBody3D) -> bool:
	return body.velocity.y < 0 and body.global_position.y > global_position.y + .48

func contact_player(body: CharacterBody3D) -> void:
	var stomp := is_stomp(body)
	if stomp or body.is_striking():
		defeat(body, stomp)
	else:
		prepare_attack(body)

func take_roll_hit(body: CharacterBody3D) -> void:
	if is_in_group(&"crawler"):
		defeat(body, false)

func defeat(body: CharacterBody3D, stomp: bool, award_coin := true) -> void:
	if defeated:
		return
	defeated = true
	var coins := 1
	if stomp:
		coins = body.stomp_enemy(Input.is_action_pressed("jump"))
	if award_coin:
		Game.collect(1, false, 0, coins)
	var t := create_tween()
	var base := visual_scale
	var away := signf(global_position.x - body.global_position.x)
	if is_zero_approx(away):
		away = body.facing
	t.tween_property(visual, "scale", base * Vector3(1.24, .48, 1.24), .09)
	t.tween_property(visual, "scale", base, .12)
	t.parallel().tween_property(visual, "position", visual.position + Vector3(.28 * away, .68, 0), .15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(visual, "rotation:z", -away * 1.45, .15)
	t.tween_property(visual, "position:y", .18, .20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(visual, "scale", base * .55, .20)
	t.tween_callback(burst)

func burst() -> void:
	emit_defeat_particles()
	queue_free()

func emit_defeat_particles() -> void:
	defeat_particles.reparent(get_parent())
	defeat_particles.global_position = visual.global_position + Vector3.UP * .35
	defeat_particles.reset_physics_interpolation()
	defeat_particles.show()
	defeat_particles.restart()

func take_rolling_stone_hit(stone: CharacterBody3D) -> void:
	defeat(stone, false)
