extends Control

const Style = preload("res://ui/hud_style.gd")
const STATUS = preload("res://ui/hud_art/status.png")
const HEART = preload("res://ui/hud_art/heart.png")
const POWER_ICONS := {
	"ears": preload("res://ui/powers/ears.svg"),
	"jump": preload("res://ui/powers/jump.svg"),
	"dig": preload("res://ui/powers/dig.svg"),
	"magnet": preload("res://ui/powers/magnet.svg"),
}

var status := TextureRect.new()
var hearts: Array[TextureRect] = []
var totals: Array[Label] = []
var treasure_label := Label.new()
var medal_label := Label.new()
var active_items := HBoxContainer.new()
var feather_icon := TextureRect.new()
var feather_timer := Label.new()
var shell_icon := TextureRect.new()
var power_icons := HBoxContainer.new()
var power_menu: Label
var counter_tweens: Dictionary = {}

func setup(menu_label: Label) -> void:
	power_menu = menu_label
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	status.texture = STATUS
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The panel texture includes the old charge bar and its gold rim.
	var panel_shading := Gradient.new()
	panel_shading.colors = PackedColorArray([Color("#2e2f36"), Color("#25272d")])
	var panel_fill := GradientTexture2D.new()
	panel_fill.gradient = panel_shading
	panel_fill.fill_to = Vector2.DOWN
	var panel_patch := TextureRect.new()
	panel_patch.texture = panel_fill
	panel_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel_patch.position = Vector2(187, 70)
	panel_patch.size = Vector2(381, 42)
	status.add_child(panel_patch)
	for index in 3:
		var heart := TextureRect.new()
		status.add_child(heart)
		heart.texture = HEART
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart.position = Vector2(192 + 60 * index, 16)
		hearts.append(heart)
	status.add_child(power_icons)
	power_icons.position = Vector2(470, 184)
	power_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Powers.granted.connect(refresh_powers)
	Powers.revoked.connect(refresh_powers)
	Powers.reset.connect(refresh_powers)
	for x in [241, 387, 527]:
		var label := Label.new()
		status.add_child(label)
		label.position = Vector2(x, 120)
		Style.label(label, 29, Color("#ffe06e"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		totals.append(label)
	status.add_child(treasure_label)
	treasure_label.position = Vector2(164, 184)
	treasure_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.label(treasure_label, 32, Color("#ecddff"))
	Game.collected.connect(update_treasure_label)
	status.add_child(medal_label)
	medal_label.position = Vector2(164, 224)
	medal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Style.label(medal_label, 32, Color("#ffd98a"))
	status.add_child(active_items)
	active_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_items.position = Vector2(400, 222)
	active_items.add_theme_constant_override("separation", 8)
	feather_icon.texture = preload("res://collectibles/items/wind_feather.svg")
	shell_icon.texture = preload("res://collectibles/items/crystal_shell.svg")
	for icon in [feather_icon, shell_icon]:
		icon.custom_minimum_size = Vector2(46, 46)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_items.add_child(feather_icon)
	active_items.add_child(feather_timer)
	active_items.add_child(shell_icon)
	Style.label(feather_timer, 32, Color("#eafff9"))
	active_items.hide()
	Game.collected.connect(pulse_counter)
	Game.changed.connect(refresh)
	refresh()

func layout(unit: float, pixel: float) -> void:
	status.position = Vector2(16, 15) * unit
	status.scale = Vector2.ONE * maxf(.555 * unit, pixel * 9.0 / 29.0)

func update_items(player: CharacterBody3D) -> void:
	var feather_seconds := ceili(player.wind_feather_time)
	feather_icon.visible = feather_seconds > 0
	feather_timer.visible = feather_icon.visible
	shell_icon.visible = player.health.crystal_guard
	active_items.visible = feather_icon.visible or shell_icon.visible
	if feather_icon.visible:
		feather_timer.text = "%d s" % feather_seconds

func update_treasure_label(_kind := 0) -> void:
	treasure_label.text = "Tesouros · %s" % Game.treasure_progress()
	medal_label.text = "Medalhas · %s" % Game.medal_progress()
	medal_label.visible = Game.medal_total > 0

func refresh() -> void:
	power_menu.visible = not Game.complete and power_icons.get_child_count() > 0
	update_treasure_label()
	for index in hearts.size():
		hearts[index].modulate = Color.WHITE if index < Game.health else Color(.33, .30, .35, .73)
	totals[0].text = "%03d" % Game.counts[0]
	totals[1].text = "%02d" % Game.counts[1]
	totals[2].text = str(Game.counts[2])

func pulse_counter(kind: int) -> void:
	if counter_tweens.has(kind):
		counter_tweens[kind].kill()
	var label := totals[kind]
	label.pivot_offset = label.size * .5
	label.scale = Vector2.ONE * 1.32
	var tween := create_tween()
	counter_tweens[kind] = tween
	tween.tween_property(label, "scale", Vector2.ONE, .22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func refresh_powers(_power := &"") -> void:
	for icon in power_icons.get_children():
		power_icons.remove_child(icon)
		icon.queue_free()
	var descriptions := PackedStringArray()
	for power in Powers.DETAILS:
		if not Powers.has(power):
			continue
		var details: Array = Powers.DETAILS[power]
		var icon := TextureRect.new()
		icon.texture = POWER_ICONS[details[2]]
		icon.custom_minimum_size = Vector2(38, 38)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		power_icons.add_child(icon)
		descriptions.append("%s · %s" % [details[0], details[1]])
	power_menu.text = "Poderes\n" + "\n".join(descriptions)
	power_menu.visible = not descriptions.is_empty() and not Game.complete
