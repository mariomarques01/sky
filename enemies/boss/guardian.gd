extends "res://enemies/mushroom/patrol.gd"

const AirMotion = preload("res://player/states/air_motion.gd")

signal health_changed(current: int)

enum Action { WINDUP, ATTACK, RECOVER, FURY }
enum Attack { JUMP, CHARGE, WAVES }

const Shard = preload("res://enemies/boss/FallingShard.tscn")
const Heart = preload("res://worlds/world_01/level_01/expansion/RecoveryHeart.tscn")
# Each list repeats until the Guardian loses another point.
const PATTERNS := {
	3: [Attack.JUMP, Attack.JUMP],
	2: [Attack.CHARGE, Attack.CHARGE, Attack.JUMP],
	1: [Attack.WAVES, Attack.JUMP, Attack.WAVES, Attack.CHARGE],
}
const REVERSE_PATTERNS := {
	3: [Attack.CHARGE, Attack.CHARGE],
	2: [Attack.JUMP, Attack.JUMP, Attack.CHARGE],
	1: [Attack.WAVES, Attack.CHARGE, Attack.JUMP, Attack.CHARGE],
}
const FURY_TIME := 2.3
const SHARD_WARNING := .8
const RIPPLE_REACH := 2.6
const RIPPLE_SPEED := 5.2

const MAX_HEALTH := 3
const GUARDIAN_MUSIC := preload("res://audio/music/guardian_loop.wav")
const REWARD := preload("res://collectibles/Aether.tscn")
const CameraRig = preload("res://camera/rig.gd")
const TELEGRAPH := preload("res://enemies/boss/telegraph.gdshader")
const SHOCKWAVE := preload("res://enemies/boss/shockwave.gdshader")
const STAR_FONT := preload("res://ui/fonts/text.ttf")
const FACING := .44
const STARS := 4
const TINTS := {
	Attack.JUMP: Color("#ffd55e"),
	Attack.CHARGE: Color("#ff5a34"),
	Attack.WAVES: Color("#5fd4ff"),
}
const FURY_TINT := Color("#ff5ce0")
const OPENING_TINT := Color("#50ead8")
const MUSIC_FADE := .5
const HIT_STOP := .05
const JUMP_WINDUP := .52
const CHARGE_WINDUP := .55
const WAVE_WINDUP := .57
const JUMP_TIME := .66
const CHARGE_TIME := .55
const RECOVERY_TIME := .55
const ARENA_RADIUS := 3.5
const WAVE_TIME := 1.0
const WAVE_SPEED := 8.0

@export var finish_beacon: PackedScene = REWARD
@export var reverse_opening := false
@export var stomp_after_charge := false
@export var activation_distance := 7.0
## Ajudante que surge em cada fúria.
@export var summon: PackedScene

var stage_loop: AudioStreamWAV
var health := MAX_HEALTH
var cooldown := 0.0
var active := false
var action := Action.WINDUP
var action_time := 0.0
var alternate_attack := false
var attack_start_x := 0.0
var attack_end_x := 0.0
var camera: CameraRig
var crystal: Area3D
var telegraph := ShaderMaterial.new()
var flashing := false
var glow := 0.0
var hit_glow := 0.0
var stars := Node3D.new()
var waves := Node3D.new()
var right_wave := MeshInstance3D.new()
var left_wave := MeshInstance3D.new()
var wave_hit := false
var charge_recovery := false
var attack := Attack.JUMP
var step := 0
var fury_start := Vector3.ZERO
var shards_left := 0
var ripple := -1.0
var helpers: Array[Node] = []
var heart_given := false

@onready var origin := position
@onready var target := get_tree().get_first_node_in_group("player") as CharacterBody3D

func _ready() -> void:
	super._ready()
	var mesh := wave_mesh()
	right_wave.mesh = mesh
	left_wave.mesh = mesh
	left_wave.scale.x = -1.0
	right_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	left_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	waves.add_child(right_wave)
	waves.add_child(left_wave)
	waves.hide()
	add_child(waves)
	RenderWarmup.stage(right_wave, mesh)
	crystal = finish_beacon.instantiate() as Area3D
	crystal.name = "GuardianCrystal"
	crystal.monitoring = false
	crystal.hide()
	add_child(crystal)
	crystal.set_process(false)
	RenderWarmup.stage(crystal.get_node("Visual"), REWARD)
	var markers := crystal.get_node_or_null("Marks") as Node3D
	if markers:
		RenderWarmup.stage(markers, finish_beacon)
	Audio.prepare_music_loop(GUARDIAN_MUSIC)
	telegraph.shader = TELEGRAPH
	# The blink overlay already sits on the model, so the glow is its next pass.
	blink_material.next_pass = telegraph
	build_stars()
	if target:
		target.get_node("State").entered.connect(_on_player_state)

## A crest that curls forward, drawn from the ground up along the depth of the arena.
static func wave_mesh() -> ArrayMesh:
	var profile := [Vector2(-.34, -.10), Vector2(-.16, .06), Vector2(-.03, .22), Vector2(.10, .34), Vector2(.25, .37), Vector2(.33, .28)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SLICES := 10
	for slice in SLICES:
		for step in profile.size() - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var across := float(slice + corner.x) / SLICES
				var up := step + corner.y
				var point: Vector2 = profile[up]
				# The middle runs ahead, which bends the wave into a crescent.
				var bow := .22 * (1.0 - pow(across * 2.0 - 1.0, 2.0))
				tool.set_uv(Vector2(across, float(up) / (profile.size() - 1)))
				tool.set_normal(Vector3.BACK)
				tool.add_vertex(Vector3(point.x + bow - .15, point.y, lerpf(-.85, .85, across)))
	var material := ShaderMaterial.new()
	material.shader = SHOCKWAVE
	tool.set_material(material)
	return tool.commit()

## Stars spin over the head while a stomp works.
func build_stars() -> void:
	add_child(stars)
	stars.position.y = 1.62
	for index in STARS:
		var star := Label3D.new()
		star.text = "★"
		star.font = STAR_FONT
		star.font_size = 80
		star.outline_size = 22
		star.pixel_size = .0032
		star.modulate = Color("#ffe06a")
		star.outline_modulate = Color("#7a3d12")
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		stars.add_child(star)
	stars.hide()

func spin_stars(dt: float) -> void:
	# On the harder fight only the marked openings count.
	stars.visible = active and not defeated and action == Action.RECOVER and (charge_recovery or not stomp_after_charge)
	if not stars.visible:
		return
	stars.rotation.y += dt * 5.2
	for index in STARS:
		var angle := TAU * index / STARS
		stars.get_child(index).position = Vector3(cos(angle) * .52, .06 * sin(clock * 9.0 + angle * 2.0), sin(angle) * .52)

func advance_patrol(dt: float) -> void:
	if not active:
		if not is_instance_valid(target) or target.recovery > 0.0:
			return
		if not sees_player(activation_distance, 3.0):
			return
		active = true
		stage_loop = Audio.current_track
		Audio.play_stage_music(null, GUARDIAN_MUSIC, MUSIC_FADE)
		camera = get_viewport().get_camera_3d() as CameraRig
		if camera:
			camera.lock_arena(global_position)
		health_changed.emit(health)
		step = 0
		_start_windup()
	_update_ripple(dt)
	cooldown = maxf(0.0, cooldown - dt)
	_advance_attack(dt)

func animate_motion(dt: float) -> void:
	var squash := .035 * sin(clock * 4.0)
	var tilt := 0.0
	if active:
		match action:
			Action.FURY:
				squash = .10 * sin(action_time * 34.0)
				tilt = .09 * sin(action_time * 27.0)
			Action.WINDUP:
				squash = .24 * clampf(action_time / _windup_duration(), 0.0, 1.0)
				if attack == Attack.WAVES:
					squash *= 1.45
				elif _jump_phase():
					tilt = -.16 * signf(target.global_position.x - global_position.x)
				else:
					tilt = .23 * signf(target.global_position.x - global_position.x)
			Action.ATTACK:
				if attack == Attack.WAVES:
					squash = .23 * exp(-action_time * 9.0)
				elif _jump_phase():
					squash = -.18 * sin(PI * clampf(action_time / _attack_duration(), 0.0, 1.0))
				else:
					squash = -.11
					tilt = -.23 * signf(attack_end_x - attack_start_x)
			Action.RECOVER:
				squash = .22 * exp(-action_time * 11.0) * cos(action_time * 15.0)
	var pose := visual_scale * Vector3(1.0 + .65 * squash, 1.0 - squash, 1.0 + .65 * squash)
	var blend := minf(dt * 16.0, 1.0)
	visual.scale = visual.scale.lerp(pose, blend)
	visual.rotation.z = lerpf(visual.rotation.z, tilt, blend)
	# Shiver before an attack, sway when dizzy.
	var charge := clampf(action_time / _windup_duration(), 0.0, 1.0) if active and action == Action.WINDUP else 0.0
	visual.position.x = .035 * charge * charge * sin(clock * 74.0)
	var look := 0.0
	if active and is_instance_valid(target):
		look = FACING * signf(target.global_position.x - global_position.x)
		if action == Action.ATTACK and attack == Attack.CHARGE:
			look = FACING * 1.5 * signf(attack_end_x - attack_start_x)
		elif stars.visible:
			look = .3 * sin(clock * 5.0)
	visual.rotation.y = lerp_angle(visual.rotation.y, look, 1.0 - exp(-10.0 * dt))
	var pulse := .82 + .18 * sin(clock * 26.0)
	glow = move_toward(glow, 1.0 if flashing else 0.0, dt * 7.0)
	hit_glow = maxf(0.0, hit_glow - dt * 4.5)
	telegraph.set_shader_parameter("strength", glow * pulse * (1.25 if action == Action.FURY else .75 + .45 * charge))
	telegraph.set_shader_parameter("hit", hit_glow)
	spin_stars(dt)

func _advance_attack(dt: float) -> void:
	action_time += dt
	match action:
		Action.FURY:
			_advance_fury()
		Action.WINDUP:
			if action_time >= _windup_duration() - .0001:
				_start_attack()
		Action.ATTACK:
			var duration := _attack_duration()
			var progress := clampf(action_time / duration, 0.0, 1.0)
			if attack == Attack.WAVES:
				_update_waves()
			else:
				position.x = lerpf(attack_start_x, attack_end_x, progress)
				if _jump_phase():
					position.y = origin.y + (6.4 if alternate_attack else 7.2) * progress * (1.0 - progress)
			if action_time >= duration:
				waves.hide()
				if attack == Attack.JUMP:
					_start_ripple()
				action = Action.RECOVER
				action_time = 0.0
				# Every jump pair, charge or wave leaves a visible opening in the harder fight.
				charge_recovery = stomp_after_charge and (attack != Attack.JUMP or alternate_attack)
				if charge_recovery:
					tint_glow(OPENING_TINT)
					_set_flash(true)
		Action.RECOVER:
			if action_time >= (1.25 if charge_recovery else RECOVERY_TIME):
				step += 1
				alternate_attack = step % 2 == 1
				_start_windup()

func _windup_duration() -> float:
	return WAVE_WINDUP if attack == Attack.WAVES else (JUMP_WINDUP if _jump_phase() else CHARGE_WINDUP)

func _attack_duration() -> float:
	if attack == Attack.WAVES:
		return WAVE_TIME
	if _jump_phase():
		return JUMP_TIME * (.92 if alternate_attack else 1.0)
	return CHARGE_TIME * (1.12 if alternate_attack else 1.0)

func _start_windup() -> void:
	charge_recovery = false
	var pattern: Array = (REVERSE_PATTERNS if reverse_opening else PATTERNS)[health]
	attack = pattern[step % pattern.size()]
	_set_flash(false)
	action = Action.WINDUP
	action_time = 0.0
	waves.hide()
	Audio.play(&"boss_warning")
	tint_glow(TINTS[attack])
	_set_flash(true)

func _start_attack() -> void:
	action = Action.ATTACK
	action_time = 0.0
	_set_flash(false)
	attack_start_x = position.x
	if attack == Attack.WAVES:
		wave_hit = false
		waves.scale = Vector3.ONE
		waves.show()
		_update_waves()
		return
	var toward := clampf((get_parent() as Node3D).to_local(target.global_position).x, origin.x - ARENA_RADIUS, origin.x + ARENA_RADIUS)
	if _jump_phase():
		attack_end_x = move_toward(position.x, toward, 2.4 if alternate_attack else 2.8)
	else:
		attack_end_x = origin.x + ARENA_RADIUS * (1.0 if toward >= position.x else -1.0)
		if is_equal_approx(attack_end_x, attack_start_x):
			attack_end_x = origin.x - (attack_end_x - origin.x)

func _jump_phase() -> bool:
	return attack == Attack.JUMP

func _start_fury() -> void:
	action = Action.FURY
	action_time = 0.0
	fury_start = position
	shards_left = 4 if health == 2 else 6
	step = 0
	alternate_attack = false
	charge_recovery = false
	waves.hide()
	ripple = -1.0
	cooldown = FURY_TIME + .1
	tint_glow(FURY_TINT)
	_set_flash(true)
	Audio.play(&"boss_roar")

func _advance_fury() -> void:
	var glide := clampf(action_time / .45, 0.0, 1.0)
	position.x = lerpf(fury_start.x, origin.x, glide)
	position.y = origin.y + 1.8 * 4.0 * glide * (1.0 - glide)
	var total := 4 if health == 2 else 6
	var interval := .3 if health == 2 else .22
	while shards_left > 0 and action_time >= .5 + interval * (total - shards_left):
		_drop_shard(total - shards_left)
		shards_left -= 1
	if action_time >= FURY_TIME:
		_summon_helper()
		_give_heart()
		cooldown = 0.0
		_start_windup()

func _drop_shard(index: int) -> void:
	var shard := Shard.instantiate() as Node3D
	# Every other shard tracks the player; the rest leave readable gaps.
	var x := origin.x + (ARENA_RADIUS + .4) * (-1.0 if index % 4 == 1 else 1.0) * (.55 if index > 3 else 1.0)
	if index % 2 == 0:
		x = (get_parent() as Node3D).to_local(target.global_position).x
	shard.position = Vector3(clampf(x, origin.x - ARENA_RADIUS - .8, origin.x + ARENA_RADIUS + .8), origin.y, 0)
	shard.warning = SHARD_WARNING
	get_parent().add_child(shard)
	helpers.append(shard)

func _summon_helper() -> void:
	if summon == null:
		return
	var helper := summon.instantiate() as Node3D
	var side := -signf(target.global_position.x - global_position.x)
	helper.position = Vector3(origin.x + ARENA_RADIUS * (side if side != 0 else 1.0), origin.y, 0)
	helper.limits = Vector2(origin.x - ARENA_RADIUS - .5, origin.x + ARENA_RADIUS + .5)
	helper.add_to_group(&"arena_helper")
	get_parent().add_child(helper)
	helpers.append(helper)

func _give_heart() -> void:
	if heart_given or Game.health > 1:
		return
	heart_given = true
	var heart := Heart.instantiate() as Node3D
	heart.position = origin + Vector3(-ARENA_RADIUS, .8, 0)
	get_parent().add_child(heart)
	helpers.append(heart)

func _clear_helpers() -> void:
	for helper in helpers:
		if is_instance_valid(helper):
			helper.queue_free()
	helpers.clear()

func _start_ripple() -> void:
	ripple = 0.0
	wave_hit = false
	Audio.play(&"boss_land", -2.0)
	target.impact.emit()

func _update_ripple(dt: float) -> void:
	if ripple < 0.0:
		return
	ripple += RIPPLE_SPEED * dt
	if ripple >= RIPPLE_REACH or attack != Attack.JUMP:
		ripple = -1.0
		if attack != Attack.WAVES or action != Action.ATTACK:
			waves.hide()
		return
	waves.show()
	waves.scale = Vector3(1.0, .72, .8)
	_place_waves(ripple)

func _update_waves() -> void:
	_place_waves(action_time * WAVE_SPEED * (.87 if alternate_attack else 1.0))

func _place_waves(distance: float) -> void:
	right_wave.position = Vector3(distance, .17, 0)
	left_wave.position = Vector3(-distance, .17, 0)
	if wave_hit or not is_instance_valid(target) or target.recovery > 0.0:
		return
	var offset := to_local(target.global_position)
	if absf(absf(offset.x) - distance) < .47 and offset.y < .40 and offset.y > -.4:
		wave_hit = true
		target.hurt(global_position.x)

func _set_flash(enabled: bool) -> void:
	flashing = enabled

func tint_glow(color: Color) -> void:
	telegraph.set_shader_parameter("tint", color)

func contact_player(body: CharacterBody3D) -> void:
	if not active or defeated or body.recovery > 0.0:
		return
	var stomp: bool = not body.is_rolling() and is_stomp(body)
	if stomp_after_charge and not charge_recovery:
		stomp = false
	var pound: bool = body.air_move == AirMotion.Move.GROUND_POUND and body.velocity.y < 0.0
	if action == Action.FURY:
		# The shield tosses the player up instead of trapping them inside the Guardian.
		if stomp or pound:
			body.bounce()
		return
	if body.is_rolling() or not (stomp or pound):
		if action == Action.ATTACK:
			body.hurt(global_position.x)
		return
	if cooldown > 0.0:
		return
	Game.hit_stop(HIT_STOP)
	health -= 1
	hit_glow = 1.0
	alternate_attack = false
	health_changed.emit(health)
	if health == 0:
		waves.hide()
		ripple = -1.0
		_clear_helpers()
		_set_flash(false)
		if camera:
			camera.focus_defeat(visual)
		Audio.play(&"boss_defeat")
		defeat(body, stomp, false)
		return
	Audio.play(&"boss_hit")
	if stomp:
		body.stomp_enemy(Input.is_action_pressed("jump"))
	clock = 0.0
	_start_fury()

func _on_player_state(state: StringName) -> void:
	if state != &"Death" or not active or defeated:
		return
	active = false
	charge_recovery = false
	health = MAX_HEALTH
	alternate_attack = false
	step = 0
	ripple = -1.0
	heart_given = false
	_clear_helpers()
	cooldown = 0.0
	clock = 0.0
	action = Action.WINDUP
	action_time = 0.0
	position = origin
	waves.hide()
	_set_flash(false)
	_release_arena()
	health_changed.emit(health)

func take_comet_hit(_body: CharacterBody3D) -> bool:
	return false

func take_rolling_stone_hit(_stone: CharacterBody3D) -> void:
	pass

func burst() -> void:
	stars.hide()
	emit_defeat_particles()
	visual.hide()
	var effects := create_tween()
	effects.tween_interval(.43)
	effects.tween_callback(_drop_reward)

func _drop_reward() -> void:
	crystal.reparent(get_parent())
	crystal.position = origin + Vector3(2.4, .72, 0)
	crystal.reset_physics_interpolation()
	crystal.show()
	crystal.set_process(true)
	crystal.set_deferred("monitoring", true)
	active = false
	_release_arena()
	queue_free()

func _release_arena() -> void:
	if camera:
		camera.release_arena()
		camera = null
	if Audio.current_track == GUARDIAN_MUSIC:
		if stage_loop:
			Audio.play_stage_music(null, stage_loop, MUSIC_FADE)
		else:
			Audio.stop_music(MUSIC_FADE)
