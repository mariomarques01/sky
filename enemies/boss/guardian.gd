extends "res://enemies/mushroom/patrol.gd"

const AirMotion = preload("res://player/states/air_motion.gd")

signal health_changed(current: int)

enum Action { WINDUP, ATTACK, RECOVER }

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
const RECOVERY_TIME := .4
const ARENA_RADIUS := 3.5
const WAVE_TIME := 1.0
const WAVE_SPEED := 8.0

@export var finish_beacon: PackedScene = REWARD
@export var reverse_opening := false
@export var stomp_after_charge := false
@export var activation_distance := 7.0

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
		_start_windup()
	cooldown = maxf(0.0, cooldown - dt)
	_advance_attack(dt)

func animate_motion(dt: float) -> void:
	var squash := .035 * sin(clock * 4.0)
	var tilt := 0.0
	if active:
		match action:
			Action.WINDUP:
				squash = .24 * clampf(action_time / _windup_duration(), 0.0, 1.0)
				if health == 1:
					squash *= 1.45
				elif _jump_phase():
					tilt = -.16 * signf(target.global_position.x - global_position.x)
				else:
					tilt = .23 * signf(target.global_position.x - global_position.x)
			Action.ATTACK:
				if health == 1:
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
		Action.WINDUP:
			if action_time >= _windup_duration() - .0001:
				_start_attack()
		Action.ATTACK:
			var duration := _attack_duration()
			var progress := clampf(action_time / duration, 0.0, 1.0)
			if health == 1:
				_update_waves()
			else:
				position.x = lerpf(attack_start_x, attack_end_x, progress)
				if _jump_phase():
					position.y = origin.y + (6.4 if alternate_attack else 7.2) * progress * (1.0 - progress)
			if action_time >= duration:
				waves.hide()
				action = Action.RECOVER
				action_time = 0.0
				charge_recovery = stomp_after_charge and health > 1 and not _jump_phase()
				if charge_recovery:
					flash_material.albedo_color = Color("#50ead8")
					_set_flash(true)
		Action.RECOVER:
			if action_time >= (1.25 if charge_recovery else RECOVERY_TIME):
				alternate_attack = not alternate_attack
				_start_windup()

func _windup_duration() -> float:
	return WAVE_WINDUP if health == 1 else (JUMP_WINDUP if _jump_phase() else CHARGE_WINDUP)

func _attack_duration() -> float:
	if health == 1:
		return WAVE_TIME
	if _jump_phase():
		return JUMP_TIME * (.92 if alternate_attack else 1.0)
	return CHARGE_TIME * (1.12 if alternate_attack else 1.0)

func _start_windup() -> void:
	charge_recovery = false
	_set_flash(false)
	action = Action.WINDUP
	action_time = 0.0
	waves.hide()
	Audio.play(&"boss_warning")
	flash_material.albedo_color = Color("#71dbff") if health == 1 else (
		Color("#ffe58b") if _jump_phase() else Color("#ff6748"))
	_set_flash(true)

func _start_attack() -> void:
	action = Action.ATTACK
	action_time = 0.0
	_set_flash(false)
	attack_start_x = position.x
	if health == 1:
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
	return health == (2 if reverse_opening else MAX_HEALTH)

func _update_waves() -> void:
	var distance := action_time * WAVE_SPEED * (.87 if alternate_attack else 1.0)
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
		_set_flash(false)
		if camera:
			camera.focus_defeat(visual)
		Audio.play(&"boss_defeat")
		defeat(body, stomp, false)
		return
	Audio.play(&"boss_hit")
	if stomp:
		body.stomp_enemy(Input.is_action_pressed("jump"))
	cooldown = .85
	clock = 0.0
	position.y = origin.y
	_start_windup()

func _on_player_state(state: StringName) -> void:
	if state != &"Death" or not active or defeated:
		return
	active = false
	charge_recovery = false
	health = MAX_HEALTH
	alternate_attack = false
	cooldown = 0.0
	clock = 0.0
	action = Action.WINDUP
	action_time = 0.0
	position = origin
	waves.hide()
	_set_flash(false)
	_release_arena()
	health_changed.emit(health)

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
