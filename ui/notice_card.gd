extends PanelContainer

## Notice at the top of the screen: an icon, a golden headline and one line of detail.
const Style = preload("res://ui/hud_style.gd")

var text := "":
	set(value):
		text = value
		rebuild()
var icon := TextureRect.new()
var headline := Label.new()
var detail := HFlowContainer.new()
var body := VBoxContainer.new()
var max_width := 760.0
var middle := 640.0
var font_px := 34
var motion: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Style.card(28, Vector2(22, 10)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	icon = Style.icon(null, 60)
	row.add_child(icon)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(body)
	body.add_child(headline)
	body.add_child(detail)
	headline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE

## The first line is the headline. A single line with key caps is a hint and has none.
func rebuild() -> void:
	var lines := text.split("\n")
	var hint := lines.size() == 1 and icon.texture != null and is_hint
	headline.visible = not hint
	detail.visible = hint or lines.size() > 1
	Style.label(headline, font_px, Style.GOLD)
	headline.text = "" if hint else lines[0]
	var room := max_width - font_px * 1.7 - 64.0
	headline.autowrap_mode = TextServer.AUTOWRAP_OFF
	var natural := headline.get_combined_minimum_size().x
	if natural > room:
		headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var words := 0.0
	if detail.visible:
		words = Style.fill_words(detail, lines[0] if hint else lines[1], font_px if hint else roundi(font_px * .8))
	body.custom_minimum_size.x = minf(maxf(natural if not hint else 0.0, words), room)
	icon.custom_minimum_size = Vector2.ONE * font_px * 1.7
	place()

var is_hint := false

func fit(center: float, width: float, px: int) -> void:
	middle = center
	max_width = width
	font_px = px
	rebuild()

func place() -> void:
	reset_size()
	position.x = middle - size.x * .5
	pivot_offset = Vector2(size.x * .5, 0)

func appear() -> void:
	if motion:
		motion.kill()
	scale = Vector2.ONE * .7
	motion = create_tween()
	motion.tween_property(self, "scale", Vector2.ONE, .26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN and is_inside_tree():
		place.call_deferred()
