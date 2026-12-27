extends Area3D
const Spores = preload("res://environment/effects/sparkles.gd")
const RenderWarmup = preload("res://environment/effects/render_warmup.gd")
const ANTICIPATION := .15
const ALERT_TIME := .24
const CHASE_MARGIN := 2.2
const ALERT_REPEAT := 3.0
const ComboPop = preload("res://environment/adventure/combo_pop.gd")
## Roam until the player shows up, warn, leap at them, then stay open for a moment.
enum Mood { ROAM, WINDUP, POUNCE, REST }
const CRAWLER_MODEL := preload("res://enemies/mushroom/GrumpyGloop.glb")
const BLINK_SHADER := preload("res://enemies/mushroom/slime_blink.gdshader")

@export var limits := Vector2(11.0,15.2)
@export var speed := 1.1
@export var chase_margin := CHASE_MARGIN
@export var sight := Vector2(5.0, 2.2)
@export_group("Bote")
@export var pounce_range := 2.1
@export var pounce_height := .75
@export var pounce_windup := .4
@export var pounce_time := .46
@export var pounce_rest := .75
@export_group("")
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
var alert_cooldown := 0.0
var mood := Mood.ROAM
var mood_time := 0.0
var pounce_from := Vector3.ZERO
var pounce_to := Vector3.ZERO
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
	alert_cooldown = maxf(0.0, alert_cooldown - dt)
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
	if not is_instance_valid(player) or player.recovery > 0.0 or player.travelling:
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
		if alert_cooldown <= 0.0:
			ComboPop.show_alert(get_parent(), global_position)
			Audio.play_near(&"alert", global_position, -4.0)
		alert_cooldown = ALERT_REPEAT
	elif not visible:
		alert_remaining = 0.0
	pursuing = visible
	alert_remaining = maxf(0.0, alert_remaining - dt)
	return pursuing and alert_remaining == 0.0

func animate_motion(dt: float) -> void:
	var attack_cue := 1.0 - attack_remaining / ANTICIPATION if is_instance_valid(attack_target) else 0.0
	var alert := sin(PI * alert_remaining / ALERT_TIME)
	var stride := sin(clock * (13.0 if pursuing else 6.0)) * absf(motion) if mood == Mood.ROAM else 0.0
	var squash := .18 * maxf(turn_cue(), attack_cue) - .13 * alert + .065 * stride
	var lean := -.17 * motion - .12 * direction * attack_cue
	match mood:
		Mood.WINDUP:
			var charge := smoothstep(0.0, 1.0, mood_time / pounce_windup)
			squash = .36 * charge + .03 * sin(clock * 62.0) * charge
			lean = .20 * direction * charge
		Mood.POUNCE:
			squash = -.24 * cos(PI * minf(mood_time / pounce_time, 1.0))
			lean = -.30 * direction
		Mood.REST:
			squash = .34 * exp(-mood_time * 8.0) * cos(mood_time * 16.0)
	var blend := minf(dt * (24.0 if mood != Mood.ROAM else 16.0), 1.0)
	var pose := visual_scale * Vector3(1.0 + squash * .55, 1.0 - squash, 1.0 + squash * .55)
	visual.scale = visual.scale.lerp(pose, blend)
	visual.position.y = lerpf(visual.position.y, .045 * absf(stride) + .26 * alert, blend)
	visual.rotation.z = lerpf(visual.rotation.z, lean + .06 * stride, blend)
	face_travel(dt)

func face_travel(dt: float) -> void:
	var yaw := direction * (.95 if pursuing or mood != Mood.ROAM else .5)
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-9.0 * dt))

func set_mood(next: Mood) -> void:
	mood = next
	mood_time = 0.0

func home() -> Node3D:
	return get_parent() as Node3D

func face_player() -> float:
	var offset := home().to_local(player.global_position).x - position.x
	if absf(offset) > .05:
		direction = 1 if offset > 0.0 else -1
		$Edge.position.x = direction * .48
	return offset

## Runs the leap once it has begun. Returns false while the enemy is free to walk.
func advance_pounce(dt: float) -> bool:
	if mood == Mood.ROAM:
		return false
	mood_time += dt
	match mood:
		Mood.WINDUP:
			if is_instance_valid(player):
				face_player()
			if mood_time >= pounce_windup:
				start_pounce()
		Mood.POUNCE:
			var progress := minf(mood_time / pounce_time, 1.0)
			position = pounce_from.lerp(pounce_to, progress) + Vector3.UP * 4.0 * pounce_height * progress * (1.0 - progress)
			if progress >= 1.0:
				Audio.play_near(&"land", global_position, -9.0)
				set_mood(Mood.REST)
		Mood.REST:
			if mood_time >= pounce_rest:
				set_mood(Mood.ROAM)
	return true

func start_pounce() -> void:
	pounce_from = position
	pounce_to = position
	# Aim a little ahead of a running player, but only over ground this enemy can land on.
	var goal := position.x + clampf(face_player() + player.velocity.x * .16, -pounce_range, pounce_range)
	goal = clampf(goal, limits.x - chase_margin * 1.4, limits.y + chase_margin * 1.4)
	var side := signf(goal - position.x)
	var travelled := 0.0
	while travelled < absf(goal - position.x):
		travelled = minf(travelled + .25, absf(goal - position.x))
		var spot := position + Vector3.RIGHT * side * travelled
		var ground := ground_below(home().to_global(spot + Vector3.RIGHT * side * .3))
		if ground.is_empty() or not clear_path(global_position + Vector3.UP * .5, home().to_global(spot) + Vector3(side * .5, .5, 0)):
			break
		pounce_to = Vector3(spot.x, home().to_local(ground.position).y, position.z)
	set_mood(Mood.POUNCE)
	Audio.play_near(&"pounce", global_position, -3.0)

func ground_below(point: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .5, point - Vector3.UP * .5)
	if is_instance_valid(player):
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func advance_patrol(dt: float) -> void:
	if advance_pounce(dt):
		return
	var edge := $Edge as RayCast3D
	var can_chase := update_pursuit(dt, speed > 0.0 and sees_player(sight.x, sight.y))
	if pursuing:
		turn_remaining = 0.0
		var offset := face_player()
		if not can_chase:
			return
		if absf(offset) <= pounce_range and absf(player.global_position.y - global_position.y) < 1.4:
			set_mood(Mood.WINDUP)
			return
		var goal := clampf(position.x + offset, limits.x - chase_margin, limits.y + chase_margin)
		edge.force_raycast_update()
		var chest := global_position + Vector3.UP * .43
		if (goal - position.x) * direction > 0.0 and edge.is_colliding() and clear_path(chest, chest + Vector3.RIGHT * direction * .62):
			position.x = move_toward(position.x, goal, maxf(speed * 1.7, 1.9) * dt)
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
	if body.spin_guard > 0.0:
		return
	if not is_instance_valid(attack_target) or not overlaps_body(attack_target):
		attack_target = body
		attack_remaining = .05 if mood == Mood.POUNCE else ANTICIPATION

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
	if not body.is_in_group("player") and "chain" in body:
		coins = maxi(1, body.chain)
	elif stomp:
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
	if not defeated:
		stone.register_hit(global_position)
		defeat(stone, false)
