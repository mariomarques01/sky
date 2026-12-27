extends Area3D

## Toca do coelho: agachar sobre ela leva até a toca ligada em `destination`.

const SINK := 1.5
const TRIP := .26

@export var destination: NodePath
## Tocas dentro de uma sala fixam a câmera neste ponto e trocam a música.
@export var room := false
@export var room_center := Vector3.ZERO

# The stick has to return to the middle before a burrow works again.
var armed := true

func _ready() -> void:
	add_to_group(&"burrow")
	if room:
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.get_node("State").entered.connect(_on_player_state)

func _on_player_state(state: StringName) -> void:
	# Losing the last heart in the room sends the player back to the level.
	if state == &"Respawn" and Audio.active_themes.has(&"burrow"):
		Audio.stop_theme(&"burrow")
		var camera := get_viewport().get_camera_3d()
		if camera and camera.has_method("release_arena"):
			camera.release_arena()

func _physics_process(_dt: float) -> void:
	if not Input.is_action_pressed("crouch"):
		armed = true
		return
	if not armed or Game.is_hit_stopped() or Game.complete:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and can_enter(body):
			travel(body)
			return

func can_enter(body: CharacterBody3D) -> bool:
	return body.is_on_floor() and not body.travelling and not body.is_rolling() and not body.sliding \
		and body.recovery <= 0.0 and body.stun <= 0.0 and absf(body.global_position.x - global_position.x) < .62

func travel(body: CharacterBody3D) -> void:
	var exit := get_node(destination) as Area3D
	exit.armed = false
	armed = false
	body.begin_travel()
	Audio.play(&"burrow")
	Audio.vibrate(16)
	var model: Node3D = body.visual
	var rest := model.position.y
	var veil := Veil.new()
	get_tree().current_scene.add_child(veil)
	# Tweens on this node stop with the pause menu.
	var trip := create_tween()
	trip.tween_property(body, "global_position:x", global_position.x, .08)
	trip.tween_property(model, "position:y", rest - SINK, TRIP).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	trip.parallel().tween_property(veil.shade, "color:a", 1.0, TRIP)
	trip.tween_callback(arrive.bind(body, exit))
	trip.tween_interval(.12)
	trip.tween_callback(Audio.play.bind(&"burrow_out"))
	trip.tween_property(model, "position:y", rest, TRIP).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	trip.parallel().tween_property(veil.shade, "color:a", 0.0, TRIP)
	trip.tween_callback(veil.queue_free)
	trip.tween_callback(body.end_travel)

func arrive(body: CharacterBody3D, exit: Area3D) -> void:
	body.global_position = exit.global_position + Vector3.UP * .03
	body.reset_physics_interpolation()
	var camera := get_viewport().get_camera_3d()
	if camera and camera.has_method("lock_arena"):
		if exit.room:
			camera.lock_arena(exit.get_parent().to_global(exit.room_center))
		else:
			camera.release_arena()
		camera.snap_pending = true
	if exit.room:
		Audio.start_theme(&"burrow")
	else:
		Audio.stop_theme(&"burrow")

class Veil extends CanvasLayer:
	var shade := ColorRect.new()

	func _init() -> void:
		layer = 0
		shade.color = Color(.07, .04, .09, 0)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)

	func _ready() -> void:
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
