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
var flash_material := StandardMaterial3D.new()
var mesh_parts: Array[MeshInstance3D] = []
var original_materials: Array[Material] = []
var flashing := false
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
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.44, .25, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#71dbff")
	mesh.material = material
	right_wave.mesh = mesh
	left_wave.mesh = mesh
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
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part in visual.find_children("*", "MeshInstance3D", true, false):
		mesh_parts.append(part)
		original_materials.append(part.material_override)
	if target:
		target.get_node("State").entered.connect(_on_player_state)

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
					flash_material.albedo_color = Color("#50ead8")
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
	flash_material.albedo_color = Color("#71dbff") if attack == Attack.WAVES else (
		Color("#ffe58b") if _jump_phase() else Color("#ff6748"))
	_set_flash(true)

func _start_attack() -> void:
	action = Action.ATTACK
	action_time = 0.0
	_set_flash(false)
	attack_start_x = position.x
	if attack == Attack.WAVES:
		wave_hit = false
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
	flash_material.albedo_color = Color("#c46bff")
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
	if flashing == enabled:
		return
	flashing = enabled
	for index in mesh_parts.size():
		mesh_parts[index].material_override = flash_material if enabled else original_materials[index]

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

func burst() -> void:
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
