extends ColorRect

const IslandMap = preload("res://ui/island_map.gd")
const Style = preload("res://ui/hud_style.gd")

const CONTROLS := """Mover · Direcional / A, D ou ← →
Pular · Pulo / Espaço ou W
Repita Pulo no ar. O Salto Dourado dá o terceiro.
Rolar · Rolo / X
Agachar ou deslizar ao correr · Direcional para baixo / S ou ↓
Parede · Encoste no ar e aperte Pulo
Canhão · Aperte Pulo para disparar
Lanterna · Bata a cabeça por baixo para tirar moedas
Botão do Sol · Pise para revelar o caminho por alguns segundos
Toca · Agache sobre a entrada
Cenoura-Cometa · Derrote inimigos só de encostar por 9 segundos
30 moedas · Um coração, ou uma Casca de Cristal com a vida cheia
Cipó · Segure ↑ no ar para agarrar e aperte Pulo para soltar
Impacto vertical · No ar, direcional para baixo / S ou ↓
Reserva · Toque no item / R
Agache ao pegar uma cenoura para guardá-la."""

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
var result := Label.new()
var restart := Button.new()
var next_level := Button.new()
var island_map := IslandMap.new()
var help := Label.new()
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
	color = Color("#14151edc")
	var center := CenterContainer.new()
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.add_child(center)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(stack)
	stack.custom_minimum_size.x = 520
	stack.add_theme_constant_override("separation",18)
	stack.add_child(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Style.label(title,52,Color("#ffe4a7"))
	stack.add_child(resume)
	Style.button(resume,"Continuar",on_resume)
	stack.add_child(profile)
	Style.button(profile,"",cycle_profile)
	stack.add_child(shake_button)
	Style.button(shake_button, "", toggle_camera_shake)
	update_shake_button()
	stack.add_child(size_button)
	Style.button(size_button, "", change_size)
	stack.add_child(opacity_button)
	Style.button(opacity_button, "", change_opacity)
	stack.add_child(side_button)
	Style.button(side_button, "", change_side)
	size_index = clampi(int(Save.data.get_value("toque", "tamanho", 1)), 0, SIZES.size()-1)
	opacity_index = clampi(int(Save.data.get_value("toque", "opacidade", 3)), 0, OPACITIES.size()-1)
	pad.left_handed = bool(Save.data.get_value("toque", "canhoto", false))
	apply_touch_settings()
	stack.add_child(help_button)
	Style.button(help_button, "Como jogar", show_help)
	stack.add_child(help)
	Style.label(help, 26, Color.WHITE)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = CONTROLS
	help.hide()
	stack.add_child(power_menu)
	Style.label(power_menu, 27, Color("#ffe5a2"))
	power_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(result)
	Style.label(result, 36, Color.WHITE)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.hide()
	stack.add_child(restart)
	Style.button(restart,"Reiniciar fase",Scenes.restart)
	stack.add_child(island_map)
	island_map.hide()
	stack.add_child(next_level)
	Style.button(next_level, "Próxima fase", Scenes.advance)
	next_level.hide()
	menu_buttons = [resume, profile, shake_button, size_button, opacity_button, side_button, restart, next_level, help_button]
	hide()

func layout(safe: Control, unit: float, pixel: float) -> void:
	stack.custom_minimum_size.x = minf(maxf(520.0, 255.0 * pixel), maxf(safe.size.x - 32.0, 0.0))
	title.add_theme_font_size_override("font_size", ceili(maxf(52.0, 17.0 * pixel)))
	help.add_theme_font_size_override("font_size", ceili(maxf(26.0, 12.0 * pixel)))
	power_menu.add_theme_font_size_override("font_size", ceili(maxf(27.0, 12.0 * pixel)))
	result.add_theme_font_size_override("font_size", ceili(maxf(36.0, 13.0 * pixel)))
	for item in menu_buttons:
		item.add_theme_font_size_override("font_size", ceili(maxf(32.0, 13.0 * pixel)))
		item.custom_minimum_size.y = maxf(74.0, pad.minimum_target)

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
	for item in [resume, profile, shake_button, size_button, opacity_button, side_button, restart]:
		item.visible = enabled
	power_menu.visible = enabled and status_view.power_icons.get_child_count() > 0

func show_help() -> void:
	help.visible = not help.visible
	set_pause_options(not help.visible)
	title.text = "Como jogar" if help.visible else Game.level.title
	help_button.text = "Voltar" if help.visible else "Como jogar"
	help_button.grab_focus()

func show_result() -> void:
	title.text = Game.level.completion_title
	for item in [resume, profile, shake_button, size_button, opacity_button, side_button, power_menu, help_button, help]:
		item.hide()
	var seconds := floori(Game.run_time)
	result.text = "Tempo · %02d:%02d\nMoedas · %d\nRecorde de cristais dourados · %d\nTesouros · %s\nCenouras %s" % [
		seconds / 60, seconds % 60, Game.counts[1], Save.data.get_value(Game.level.save_section, "recorde", 0), Game.treasure_progress(), Powers.carrot_progress()]
	result.text += "\nEstrelas · %s" % Game.treasure_rating()
	if Game.medal_total > 0:
		result.text += "\nMedalhas do Sol · %s" % Game.medal_progress()
	if Game.goal_bonus > 0:
		result.text += "\nBônus de altura · +%d moedas" % Game.goal_bonus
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
