extends Area3D
const Spores = preload("res://environment/effects/sparkles.gd")
const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const ANTICIPATION := .15
const ALERT_TIME := .24
const CHASE_MARGIN := .95
const CRAWLER_MODEL := preload("res://enemies/mushroom/GrumpyGloop.glb")
const BLINK_SHADER := preload("res://enemies/mushroom/slime_blink.gdshader")

@export var limits := Vector2(11.0,15.2)
@export var speed := 1.1
@export var chase_margin := CHASE_MARGIN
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
var alert_remaining := 0.0
var pursuing := false
var motion := 0.0
@onready var visual := $Visual as Node3D
@onready var visual_scale := visual.scale
@onready var player := get_tree().get_first_node_in_group("player") as CharacterBody3D

func _ready() -> void:
	if visual.get_child_count() == 0:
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
	var previous_position := position
	advance_patrol(dt)
	motion = clampf((position.x - previous_position.x) / (dt * maxf(speed, .1)), -1.0, 1.0)
	var previous_target := attack_target
	for body: Node3D in get_overlapping_bodies():
		if body.is_in_group("player"):
			if body.comet_time > 0.0 and take_comet_hit(body):
				return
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

	animate_motion(dt)

func sees_player(distance: float, height: float) -> bool:
	if not is_instance_valid(player):
		return false
	var offset := player.global_position - global_position
	if absf(offset.x) > distance or absf(offset.y) > height or absf(offset.z) > 1.0:
		return false
	return clear_path(global_position + Vector3.UP * .65, player.global_position + Vector3.UP * .65)

func clear_path(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	if is_instance_valid(player):
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func update_pursuit(dt: float, visible: bool) -> bool:
	if visible and not pursuing:
		alert_remaining = ALERT_TIME
	elif not visible:
		alert_remaining = 0.0
	pursuing = visible
	alert_remaining = maxf(0.0, alert_remaining - dt)
	return pursuing and alert_remaining == 0.0

func animate_motion(dt: float) -> void:
	var attack_cue := 1.0 - attack_remaining / ANTICIPATION if is_instance_valid(attack_target) else 0.0
	var alert := sin(PI * alert_remaining / ALERT_TIME)
	var stride := sin(clock * (11.0 if pursuing else 6.0)) * absf(motion)
	var squash := .18 * maxf(turn_cue(), attack_cue) - .13 * alert + .065 * stride
	var lean := -.17 * motion - .12 * direction * attack_cue
	var blend := minf(dt * 16.0, 1.0)
	var pose := visual_scale * Vector3(1.0 + squash * .55, 1.0 - squash, 1.0 + squash * .55)
	visual.scale = visual.scale.lerp(pose, blend)
	visual.position.y = lerpf(visual.position.y, .045 * absf(stride) + .10 * alert, blend)
	visual.rotation.z = lerpf(visual.rotation.z, lean + .06 * stride, blend)

func advance_patrol(dt: float) -> void:
	var edge := $Edge as RayCast3D
	var local_player := position
	var visible := speed > 0.0 and sees_player(3.2, 1.15)
	if visible:
		local_player = (get_parent() as Node3D).to_local(player.global_position)
		visible = local_player.x >= limits.x - chase_margin and local_player.x <= limits.y + chase_margin
	var can_chase := update_pursuit(dt, visible)
	if pursuing:
		turn_remaining = 0.0
		if absf(local_player.x - position.x) > .05:
			direction = 1 if local_player.x > position.x else -1
			edge.position.x = direction * .48
			edge.force_raycast_update()
			var chest := global_position + Vector3.UP * .43
			if can_chase and edge.is_colliding() and clear_path(chest, chest + Vector3.RIGHT * direction * .62):
				position.x = move_toward(position.x, local_player.x, maxf(speed * 1.5, 1.6) * dt)
		return
	if position.x < limits.x or position.x > limits.y:
		direction = 1 if position.x < limits.x else -1
		turn_remaining = 0.0
		edge.position.x = direction * .48
		edge.force_raycast_update()
	if turn_remaining > 0.0:
		turn_remaining = maxf(0.0, turn_remaining - dt)
		if turn_remaining <= .0001:
			turn_remaining = 0.0
			direction = -direction
			edge.position.x = direction * .48
	else:
		var limit := limits.x if direction < 0 else limits.y
		if not edge.is_colliding() or (limit - position.x) * direction <= 0:
			turn_remaining = ANTICIPATION
		else:
			position.x = move_toward(position.x, limit, speed * dt)
			if position.x == limit:
				turn_remaining = ANTICIPATION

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
	if not defeated and roll_vulnerable:
		body.roll_chain = mini(body.roll_chain + 1, 5)
		defeat(body, false)
		body.register_roll_hit(global_position)

func take_comet_hit(body: CharacterBody3D) -> bool:
	body.comet_chain = mini(body.comet_chain + 1, 5)
	defeat(body, false)
	body.register_comet_hit(global_position)
	return true

func defeat(body: CharacterBody3D, stomp: bool, award_coin := true) -> void:
	if defeated:
		return
	defeated = true
	var coins := 1
	if stomp:
		coins = body.stomp_enemy(Input.is_action_pressed("jump"))
	elif body.is_in_group("player") and body.comet_time > 0.0:
		coins = maxi(1, body.comet_chain)
	elif body.is_in_group("player") and body.is_rolling():
		coins = maxi(1, body.roll_chain)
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

func take_crush() -> void:
	if not defeated:
		defeated = true
		burst()

func take_rolling_stone_hit(stone: CharacterBody3D) -> void:
	defeat(stone, false)
