extends ProgressBar

## Plate of the boss fight: its emblem, its name and one gem for each blow it still takes.
const Style = preload("res://ui/hud_style.gd")
const FULL := Color("#ff4a6a")
const EMPTY := Color("#2b1a28")

var title := "GUARDIÃO"
var rest := Vector2.ZERO
var slide := 0.0
var lost := 0.0
var lost_index := -1
var motion: Tween
var plate := Style.card(30, Vector2.ZERO)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_percentage = false
	add_theme_stylebox_override("background", StyleBoxEmpty.new())
	add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	set_process(false)

func settle() -> void:
	position = rest + Vector2(0, size.y * 2.2 * slide)
	queue_redraw()

func show_health(current: int, shown: bool) -> void:
	var before := int(value)
	value = current
	if shown and not visible:
		slide = 1.0
		settle()
		show()
		restart_motion().tween_method(set_slide, 1.0, 0.0, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif shown and current < before:
		slide = 0.0
		lost_index = current
		restart_motion().tween_method(set_lost, 1.0, 0.0, .7).set_ease(Tween.EASE_OUT)
	elif not shown:
		if motion:
			motion.kill()
		hide()
	queue_redraw()

func restart_motion() -> Tween:
	if motion:
		motion.kill()
	motion = create_tween().set_ignore_time_scale()
	return motion

func set_slide(amount: float) -> void:
	slide = amount
	settle()

func set_lost(amount: float) -> void:
	lost = amount
	position = rest + Vector2(sin(amount * 40.0) * 7.0 * amount, 0)
	queue_redraw()

func gem(center: Vector2, radius: float, shade: Color) -> void:
	var points := PackedVector2Array()
	for corner in 6:
		points.append(center + Vector2.from_angle(TAU * corner / 6.0 - PI * .5) * radius)
	draw_colored_polygon(points, shade)
	draw_colored_polygon(PackedVector2Array([points[5], points[0], points[1], center]), shade.lightened(.28))
	draw_colored_polygon(PackedVector2Array([points[2], points[3], points[4], center]), shade.darkened(.24))
	points.append(points[0])
	draw_polyline(points, Style.RIM, maxf(2.0, radius * .15), true)

func _draw() -> void:
	var high := size.y
	plate.set_corner_radius_all(roundi(high * .5))
	draw_style_box(plate, Rect2(Vector2.ZERO, size))
	draw_emblem(Vector2(high * .56, high * .5), high * .60)
	var px := roundi(high * .46)
	var left := high * 1.22
	var baseline := high * .5 + Style.TITLE.get_ascent(px) * .5 - Style.TITLE.get_descent(px) * .5
	draw_string_outline(Style.TITLE, Vector2(left, baseline + 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ceili(px * .24), Style.INK)
	draw_string(Style.TITLE, Vector2(left, baseline), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Style.GOLD)
	var radius := high * .27
	for index in int(max_value):
		var center := Vector2(size.x - high * .55 - (max_value - 1 - index) * radius * 2.35, high * .5)
		gem(center, radius, FULL if index < int(value) else EMPTY)
		if index == lost_index and lost > 0.0:
			draw_circle(center, radius * (1.0 + 1.3 * (1.0 - lost)), Color(1, .95, .8, lost))

## The spiky silhouette of the Guardian with its angry eyes.
func draw_emblem(center: Vector2, radius: float) -> void:
	var spikes := PackedVector2Array()
	for step in 18:
		var reach := radius * (1.0 if step % 2 == 0 else .74)
		spikes.append(center + Vector2.from_angle(TAU * step / 18.0 - PI * .5) * reach)
	draw_colored_polygon(spikes, Color("#6b2bb0"))
	spikes.append(spikes[0])
	draw_polyline(spikes, Style.RIM, maxf(2.0, radius * .08), true)
	draw_circle(center + Vector2(0, radius * .05), radius * .62, Color("#9b4be0"))
	for side: float in [-1.0, 1.0]:
		var eye := center + Vector2(side * radius * .27, radius * .06)
		draw_circle(eye, radius * .17, Color("#fff4c8"))
		draw_circle(eye - Vector2(side * radius * .04, -radius * .03), radius * .08, Style.INK)
		draw_line(eye + Vector2(-side * radius * .20, -radius * .08), eye + Vector2(side * radius * .24, -radius * .28), Color("#3a1266"), radius * .13)
