extends ColorRect

const IslandMap = preload("res://ui/island_map.gd")
const Style = preload("res://ui/hud_style.gd")

const ResultCard = preload("res://ui/result_card.gd")
const ControlsGuide = preload("res://ui/controls_guide.gd")
const ICONS := {
	"clock": preload("res://ui/hud_art/icon_clock.svg"),
	"coin": preload("res://ui/hud_art/icon_coin.svg"),
	"crystal": preload("res://ui/hud_art/icon_crystal.svg"),
	"chest": preload("res://ui/hud_art/icon_chest.svg"),
	"carrot": preload("res://ui/hud_art/icon_carrot.svg"),
	"medal": preload("res://ui/hud_art/icon_medal.svg"),
	"flag": preload("res://ui/hud_art/icon_flag.svg"),
}

var title := Label.new()
var resume := Button.new()
var profile := Button.new()
var shake_button := Button.new()
const SIZES := [0.8, 1.0, 1.25]
const OPACITIES := [0.4, 0.65, 0.85, 1.0]
var size_button := Button.new()
var opacity_button := Button.new()
var side_button := Button.new()
var size_index := 1
var opacity_index := 3
var menu_buttons: Array[Button] = []
var result := ResultCard.new()
var card := PanelContainer.new()
var options := GridContainer.new()
var heading := Label.new()
var open_map := Button.new()
var sound_button := Button.new()
var restart := Button.new()
var next_level := Button.new()
var island_map := IslandMap.new()
var help := ControlsGuide.new()
var help_button := Button.new()
var stack := VBoxContainer.new()
var power_menu := Label.new()
var world: Node
var pad: Control
var status_view: Control

func setup(level_world: Node, touch_pad: Control, status_panel: Control, on_resume: Callable) -> void:
	world = level_world
	pad = touch_pad
	status_view = status_panel
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#0e1220b8")
	var center := CenterContainer.new()
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(center)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var air := MarginContainer.new()
	for side in ["margin_top", "margin_bottom"]:
		air.add_theme_constant_override(side, 12)
	center.add_child(air)
	air.add_child(card)
	card.add_theme_stylebox_override("panel", Style.card(34, Vector2(28, 16)))
	card.add_child(stack)
	stack.add_theme_constant_override("separation", 9)
	stack.add_child(heading)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.label(heading, 24, Style.CREAM, false)
	stack.add_child(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.label(title, 52, Style.GOLD)
	stack.add_child(resume)
	Style.button(resume, "Continuar", on_resume, true)
	stack.add_child(options)
	options.add_theme_constant_override("h_separation", 12)
	options.add_theme_constant_override("v_separation", 9)
	add_option(restart, "Reiniciar fase", Scenes.restart)
	add_option(open_map, "Sair para o mapa", Scenes.open_map)
	add_option(help_button, "Como jogar", show_help)
	add_option(sound_button, "", cycle_sound)
	update_sound_button()
	add_option(profile, "", cycle_profile)
	add_option(size_button, "", change_size)
	add_option(opacity_button, "", change_opacity)
	add_option(side_button, "", change_side)
	add_option(shake_button, "", toggle_camera_shake)
	update_shake_button()
	size_index = clampi(int(Save.data.get_value("toque", "tamanho", 1)), 0, SIZES.size()-1)
	opacity_index = clampi(int(Save.data.get_value("toque", "opacidade", 3)), 0, OPACITIES.size()-1)
	pad.left_handed = bool(Save.data.get_value("toque", "canhoto", false))
	apply_touch_settings()
	stack.add_child(help)
	help.hide()
	stack.add_child(power_menu)
	Style.label(power_menu, 27, Style.CREAM, false)
	power_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	power_menu.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(result)
	result.hide()
	stack.add_child(island_map)
	island_map.hide()
	stack.add_child(next_level)
	Style.button(next_level, "Próxima fase", Scenes.advance, true)
	stack.move_child(next_level, island_map.get_index())
	next_level.hide()
	menu_buttons = [resume, profile, shake_button, size_button, opacity_button, side_button, restart, open_map, sound_button, next_level, help_button]
	hide()

func add_option(button: Button, caption: String, callback: Callable) -> void:
	options.add_child(button)
	Style.button(button, caption, callback)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func layout(safe: Control, unit: float, pixel: float) -> void:
	var portrait := safe.size.x < safe.size.y
	var body := ceili(maxf(22.0 * unit, 12.0 * pixel))
	stack.custom_minimum_size.x = maxf(0.0, minf(maxf(900.0 * unit, 330.0 * pixel), safe.size.x - 100.0))
	options.columns = 1 if portrait or Game.complete else 2
	heading.add_theme_font_size_override("font_size", body)
	title.add_theme_font_size_override("font_size", ceili(maxf(40.0 * unit, 18.0 * pixel)))
	help.fit(body, 1 if portrait else 2)
	power_menu.add_theme_font_size_override("font_size", body)
	result.fit(body, 1 if portrait else 2)
	for item in menu_buttons:
		item.add_theme_font_size_override("font_size", ceili(maxf(28.0 * unit, 14.0 * pixel)))
		item.custom_minimum_size.y = maxf(56.0 * unit, pad.minimum_target)

func change_size() -> void:
	size_index = (size_index + 1) % SIZES.size()
	Save.write("toque", "tamanho", size_index)
	apply_touch_settings()

func change_opacity() -> void:
	opacity_index = (opacity_index + 1) % OPACITIES.size()
	Save.write("toque", "opacidade", opacity_index)
	apply_touch_settings()

func change_side() -> void:
	pad.left_handed = not pad.left_handed
	Save.write("toque", "canhoto", pad.left_handed)
	apply_touch_settings()

func apply_touch_settings() -> void:
	pad.size_factor = SIZES[size_index]
	pad.modulate.a = OPACITIES[opacity_index]
	size_button.text = "Tamanho · %d%%" % roundi(pad.size_factor * 100)
	opacity_button.text = "Opacidade · %d%%" % roundi(pad.modulate.a * 100)
	side_button.text = "Direcional · " + ("Direita (canhoto)" if pad.left_handed else "Esquerda")
	pad.layout()

func cycle_profile() -> void:
	Audio.play(&"ui")
	var q := (int(world.get("quality"))+1)%3
	world.call("set_quality",q)
	Save.write("video","perfil",q)
	update_profile()
func update_profile() -> void:
	profile.text = "Gráficos · "+str(["Baixo","Médio","Alto"][int(world.get("quality"))])
func cycle_sound() -> void:
	Save.write("audio", "som", (Audio.sound_setting() + 1) % Audio.SOUND_NAMES.size())
	Audio.apply_sound_setting()
	update_sound_button()

func update_sound_button() -> void:
	sound_button.text = "Som · %s" % Audio.SOUND_NAMES[Audio.sound_setting()]

func toggle_camera_shake() -> void:
	var reduced := not bool(Save.data.get_value("video", "tremor_reduzido", false))
	Save.write("video", "tremor_reduzido", reduced)
	var camera := get_viewport().get_camera_3d()
	if camera and "reduced_shake" in camera:
		camera.reduced_shake = reduced
	update_shake_button()

func update_shake_button() -> void:
	shake_button.text = "Tremor de câmera · %s" % ("Reduzido" if Save.data.get_value("video", "tremor_reduzido", false) else "Normal")

func set_pause_options(enabled: bool) -> void:
	for item in options.get_children():
		item.visible = enabled or item == help_button
	options.columns = 1 if not enabled or size.x < size.y else 2
	resume.visible = enabled
	power_menu.visible = enabled and status_view.power_icons.get_child_count() > 0

func show_help() -> void:
	help.visible = not help.visible
	set_pause_options(not help.visible)
	stack.move_child(options, help.get_index() if help.visible else resume.get_index() + 1)
	heading.text = Game.level.title if help.visible else "Jogo pausado"
	title.text = "Como jogar" if help.visible else Game.level.title
	help_button.text = "Voltar" if help.visible else "Como jogar"
	help_button.grab_focus()

## Called each time the pause opens: the card drops in with the island's name.
func open() -> void:
	heading.text = "Jogo pausado"
	title.text = Game.level.title
	drop_in()

func drop_in() -> void:
	card.pivot_offset = card.size * .5
	card.scale = Vector2.ONE * .92
	modulate.a = 0.0
	var tween := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(card, "scale", Vector2.ONE, .2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, .12)

func show_result() -> void:
	heading.text = Game.level.title
	title.text = Game.level.completion_title
	for item in [resume, profile, shake_button, size_button, opacity_button, side_button, power_menu, help_button, open_map, sound_button, help]:
		item.hide()
	stack.move_child(options, next_level.get_index() + 1)
	restart.text = "Jogar de novo"
	options.columns = 1
	var seconds := floori(Game.run_time)
	var rows := [
		[ICONS.clock, "Tempo", "%02d:%02d" % [seconds / 60, seconds % 60]],
		[ICONS.coin, "Moedas", str(Game.counts[1])],
		[ICONS.chest, "Tesouros", Game.treasure_progress()],
		[ICONS.carrot, "Cenouras", Powers.carrot_progress()],
		[ICONS.crystal, "Recorde de cristais", str(Save.data.get_value(Game.level.save_section, "recorde", 0))],
	]
	if Game.medal_total > 0:
		rows.append([ICONS.medal, "Medalhas do Sol", Game.medal_progress()])
	if Game.goal_bonus > 0:
		rows.append([ICONS.flag, "Bônus de altura", "+%d moedas" % Game.goal_bonus])
	result.show_rows(rows, Game.treasure_stars())
	drop_in()
	result.show()
	show()
	update_profile()
	next_level.visible = Game.level.next_island >= 0
	island_map.refresh(Game.level.save_section)
	island_map.show()
	if next_level.visible:
		next_level.grab_focus()
	else:
		island_map.focus_first()
