extends "res://enemies/mushroom/patrol.gd"

@export var amplitude := Vector2(1.35, .48)
@onready var origin := position
const TERRITORY := 1.6

func advance_patrol(dt: float) -> void:
	if advance_pounce(dt):
		return
	var can_chase := update_pursuit(dt, speed > 0.0 and sees_player(sight.x, sight.y))
	if pursuing:
		face_player()
		var offset := player.global_position - global_position
		if can_chase and offset.length() < pounce_range:
			set_mood(Mood.WINDUP)
		elif can_chase:
			var destination := reachable(home().to_local(player.global_position) + Vector3.UP * .9)
			fly_to(position.move_toward(destination, 2.6 * dt))
		return
	var route := origin + Vector3(amplitude.x * sin(clock * speed), amplitude.y * sin(2 * clock * speed), 0)
	if absf(route.x - position.x) > .02:
		direction = 1 if route.x > position.x else -1
	position = position.move_toward(route, maxf(2.8, absf(speed) * (absf(amplitude.x) + 2.0 * absf(amplitude.y))) * dt)

func reachable(point: Vector3) -> Vector3:
	return Vector3(
		clampf(point.x, origin.x - absf(amplitude.x) - TERRITORY, origin.x + absf(amplitude.x) + TERRITORY),
		clampf(point.y, origin.y - 1.5, origin.y + 1.2), origin.z)

func fly_to(next: Vector3) -> bool:
	var lift := Vector3.UP * .18
	if not clear_path(global_position + lift, home().to_global(next) + lift):
		return false
	position = next
	return true

func start_pounce() -> void:
	pounce_from = position
	var target := home().to_local(player.global_position) + Vector3(player.velocity.x * .14, .3, 0)
	pounce_to = reachable(target + (target - position).normalized() * .5)
	face_player()
	set_mood(Mood.POUNCE)
	Audio.play_near(&"pounce", global_position, -3.0)

## Dives in a straight line, then climbs back to its route while it catches its breath.
func advance_pounce(dt: float) -> bool:
	if mood == Mood.POUNCE:
		mood_time += dt
		var progress := smoothstep(0.0, 1.0, minf(mood_time / pounce_time, 1.0))
		if not fly_to(pounce_from.lerp(pounce_to, progress)) or mood_time >= pounce_time:
			set_mood(Mood.REST)
		return true
	if mood == Mood.REST:
		position = position.move_toward(origin, 1.8 * dt)
	return super(dt)

func animate_motion(dt: float) -> void:
	super.animate_motion(dt)
	var flutter := sin(clock * (17.0 if pursuing else 10.0))
	visual.position.y += .055 * flutter * minf(dt * 16.0, 1.0)
	visual.rotation.z += .035 * flutter * minf(dt * 12.0, 1.0)

func turn_cue() -> float:
	if pursuing or mood != Mood.ROAM or is_zero_approx(speed) or is_zero_approx(amplitude.x):
		return 0.0
	var phase := clock * absf(speed)
	var angle_to_turn := fposmod(PI * .5 - phase, PI)
	return clampf(1.0 - angle_to_turn / (absf(speed) * ANTICIPATION), 0.0, 1.0)

func contact_player(body: CharacterBody3D) -> void:
	if is_stomp(body):
		defeat(body, true)
	else:
		prepare_attack(body)
