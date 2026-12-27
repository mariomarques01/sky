extends Control

const Style = preload("res://ui/hud_style.gd")
const PLATE = preload("res://ui/hud_art/status_plate.svg")
const PORTRAIT = preload("res://ui/hud_art/portrait.png")
const COUNTER_ICONS := [preload("res://ui/hud_art/icon_crystal.svg"), preload("res://ui/hud_art/icon_coin.svg"), preload("res://ui/hud_art/icon_carrot.svg")]
const CHEST = preload("res://ui/hud_art/icon_chest.svg")
const MEDAL = preload("res://ui/hud_art/icon_medal.svg")
const PLATE_SIZE := Vector2(620, 240)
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
var portrait := TextureRect.new()
var medal_icon: TextureRect
var shown_health := -1
var counter_tweens: Dictionary = {}

func setup(menu_label: Label) -> void:
	power_menu = menu_label
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	status.texture = PLATE
	status.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	status.size = PLATE_SIZE
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(portrait, PORTRAIT, Vector2(92, 92), 146)
	for index in 3:
		var heart := TextureRect.new()
		place(heart, HEART, Vector2(228 + 64 * index, 58), 60)
		hearts.append(heart)
	status.add_child(power_icons)
	power_icons.position = Vector2(410, 36)
	power_icons.size.x = 172
	power_icons.alignment = BoxContainer.ALIGNMENT_END
	power_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Powers.granted.connect(refresh_powers)
	Powers.revoked.connect(refresh_powers)
	Powers.reset.connect(refresh_powers)
	for index in 3:
		var left := 198.0 + 136.0 * index
		place(TextureRect.new(), COUNTER_ICONS[index], Vector2(left + 20, 123), 54)
		totals.append(add_number(Rect2(left + 46, 98, 72, 50), 38, Style.CREAM))
	place(TextureRect.new(), CHEST, Vector2(232, 203), 42)
	treasure_label = add_number(Rect2(256, 178, 72, 50), 30, Style.GOLD)
	medal_icon = place(TextureRect.new(), MEDAL, Vector2(360, 203), 42)
	medal_label = add_number(Rect2(384, 178, 72, 50), 30, Style.GOLD)
	Game.collected.connect(update_treasure_label)
	status.add_child(active_items)
	active_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_items.position = Vector2(490, 180)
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

func place(rect: TextureRect, texture: Texture2D, center: Vector2, side: float) -> TextureRect:
	status.add_child(rect)
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2.ONE * side
	rect.position = center - rect.size * .5
	rect.pivot_offset = rect.size * .5
	return rect

func add_number(area: Rect2, px: int, color: Color) -> Label:
	var number := Label.new()
	status.add_child(number)
	Style.label(number, px, color)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.position = area.position
	number.size = area.size
	number.pivot_offset = area.size * .5
	return number

func layout(unit: float, pixel: float) -> void:
	status.position = Vector2(16, 15) * unit
	status.scale = Vector2.ONE * maxf(.555 * unit, pixel * 11.0 / 38.0)

func update_items(player: CharacterBody3D) -> void:
	var feather_seconds := ceili(player.wind_feather_time)
	feather_icon.visible = feather_seconds > 0
	feather_timer.visible = feather_icon.visible
	shell_icon.visible = player.health.crystal_guard
	active_items.visible = feather_icon.visible or shell_icon.visible
	if feather_icon.visible:
		feather_timer.text = "%d s" % feather_seconds

func update_treasure_label(_kind := 0) -> void:
	treasure_label.text = Game.treasure_progress()
	medal_label.text = Game.medal_progress()
	medal_label.visible = Game.medal_total > 0
	medal_icon.visible = medal_label.visible

func refresh() -> void:
	power_menu.visible = not Game.complete and power_icons.get_child_count() > 0
	update_treasure_label()
	for index in hearts.size():
		hearts[index].modulate = Color.WHITE if index < Game.health else Color(.16, .15, .2, .9)
	if shown_health >= 0 and Game.health != shown_health:
		react_to_health(Game.health > shown_health)
	shown_health = Game.health
	totals[0].text = str(Game.counts[0])
	totals[1].text = str(Game.counts[1])
	totals[2].text = str(Game.counts[2])

func pulse_counter(kind: int) -> void:
	if counter_tweens.has(kind):
		counter_tweens[kind].kill()
	var number := totals[kind]
	number.scale = Vector2.ONE * 1.4
	number.modulate = Color(1.0, .86, .4)
	var tween := create_tween().set_parallel()
	counter_tweens[kind] = tween
	tween.tween_property(number, "scale", Vector2.ONE, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(number, "modulate", Color.WHITE, .28)

## The heart that changed pops, and the portrait flinches or cheers with it.
func react_to_health(gained: bool) -> void:
	var heart := hearts[clampi(Game.health - 1 if gained else Game.health, 0, hearts.size() - 1)]
	var tween := create_tween().set_parallel()
	heart.scale = Vector2.ONE * 1.7
	tween.tween_property(heart, "scale", Vector2.ONE, .4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	portrait.modulate = Color(1.5, 1.4, .9) if gained else Color(1.6, .45, .45)
	tween.tween_property(portrait, "modulate", Color.WHITE, .5)
	portrait.scale = Vector2.ONE * 1.06
	tween.tween_property(portrait, "scale", Vector2.ONE, .4)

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
		icon.custom_minimum_size = Vector2(46, 46)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		power_icons.add_child(icon)
		descriptions.append("%s · %s" % [details[0], details[1]])
	power_menu.text = "\n".join(descriptions)
	power_menu.visible = not descriptions.is_empty() and not Game.complete
