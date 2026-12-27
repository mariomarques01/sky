extends "res://enemies/mushroom/patrol.gd"

## A stomp closes the shell for a while. Touching it then kicks it along the ground.
const RollingStone = preload("res://enemies/variants/RollingStone.tscn")
const AirMotion = preload("res://player/states/air_motion.gd")
const TUCK_TIME := 5.0
const WAKE_WARNING := 1.2

var stone: CharacterBody3D
var tucked := 0.0
# The player has to step off the shell before a touch counts as a kick.
var clear_of_player := false
@onready var dome := $Visual/Shell as Node3D
@onready var slime := $Visual/Slime as Node3D
@onready var dome_height := dome.position.y
@onready var slime_scale := slime.scale

func _ready() -> void:
	super._ready()
	add_to_group(&"kick_shell")
	stone = RollingStone.instantiate() as CharacterBody3D
	stone.process_mode = Node.PROCESS_MODE_DISABLED
	stone.hide()
	stone.get_node("Contact").monitoring = false
	add_child(stone)
	RenderWarmup.stage(stone.get_node("Visual"), RollingStone)

func advance_patrol(dt: float) -> void:
	if tucked <= 0.0:
		super(dt)
		return
	tucked = maxf(0.0, tucked - dt)
	if is_instance_valid(player) and not overlaps_body(player):
		clear_of_player = true
	if tucked <= 0.0:
		set_mood(Mood.ROAM)

func animate_motion(dt: float) -> void:
	# The slime ducks and the dome drops to the ground.
	var hiding := 1.0 - exp(-22.0 * dt)
	var closed := tucked > 0.0
	dome.position.y = lerpf(dome.position.y, .05 if closed else dome_height, hiding)
	slime.scale = slime.scale.lerp(slime_scale * (.05 if closed else 1.0), hiding)
	slime.visible = slime.scale.x > slime_scale.x * .15
	if not closed:
		super(dt)
		return
	visual.scale = visual.scale.lerp(visual_scale, hiding)
	visual.position.y = lerpf(visual.position.y, 0.0, hiding)
	visual.rotation.z = .08 * sin(clock * 60.0) if tucked < WAKE_WARNING else lerpf(visual.rotation.z, 0.0, hiding)

func contact_player(body: CharacterBody3D) -> void:
	if is_stomp(body):
		if tucked > 0.0:
			try_kick(body)
		else:
			tuck(body)
	else:
		prepare_attack(body)

func prepare_attack(body: CharacterBody3D) -> void:
	if tucked > 0.0:
		try_kick(body)
	else:
		super(body)

func tuck(body: CharacterBody3D) -> void:
	tucked = TUCK_TIME
	clear_of_player = false
	attack_target = null
	pursuing = false
	set_mood(Mood.ROAM)
	body.stomp_enemy(Input.is_action_pressed("jump"))

func try_kick(body: CharacterBody3D) -> void:
	if not clear_of_player or defeated or body.air_move == AirMotion.Move.GROUND_POUND:
		return
	retire()
	release_kicked.call_deferred(body)

func take_ground_pound(body: CharacterBody3D) -> void:
	if defeated:
		return
	retire()
	spawn_stone.call_deferred(body)

func retire() -> void:
	defeated = true
	remove_from_group(&"kick_shell")
	hide()
	set_physics_process(false)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	Game.collect(1)

func release_kicked(body: CharacterBody3D) -> void:
	spawn_stone(null)
	stone.kick(body)

func spawn_stone(source: CharacterBody3D) -> void:
	stone.reparent(get_parent())
	stone.position = position
	stone.reset_physics_interpolation()
	stone.pound_source = source
	stone.get_node("Contact").monitoring = true
	stone.process_mode = Node.PROCESS_MODE_INHERIT
	stone.show()
