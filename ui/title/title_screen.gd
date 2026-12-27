extends Control

const IslandMap = preload("res://ui/island_map.gd")
const SafeArea = preload("res://ui/safe_area.gd")

const FONT := preload("res://ui/fonts/hud.ttf")
const CONTROLS := preload("res://ui/hud.gd").CONTROLS
const SPLASH_ART := preload("res://ui/title/splash.webp")
const MENU_ART := preload("res://ui/title/menu.webp")
const START_ART := preload("res://ui/title/start.webp")
const PLAY_ART := preload("res://ui/title/play.webp")
const MAP_ART := preload("res://ui/title/map.webp")
const SETTINGS_ART := preload("res://ui/title/settings.webp")
const HELP_ART := preload("res://ui/title/help.webp")

var backdrop := TextureRect.new()
var start_button: Button
var menu := HBoxContainer.new()
var overlay := ColorRect.new()
var panel := VBoxContainer.new()
var scroll := ScrollContainer.new()
var web_resize_callback: JavaScriptObject
var active_menu_button: Button
var full_map: Control

func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color("#251535")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE

	start_button = make_button(self, "Toque para começar", show_menu, START_ART)
	add_child(menu)
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	make_button(menu, "Jogar", show_islands, PLAY_ART)
	make_button(menu, "Mapa das ilhas", show_islands, MAP_ART)
	make_button(menu, "Configurações", show_settings, SETTINGS_ART)
	make_button(menu, "Como jogar", show_help, HELP_ART)
	menu.hide()

	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("#190f21eb")
	overlay.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var center := CenterContainer.new()
	scroll.add_child(center)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(panel)
	panel.add_theme_constant_override("separation", 14)
	overlay.hide()

	resized.connect(layout)
	if OS.has_feature("web"):
		web_resize_callback = JavaScriptBridge.create_callback(func(_args): layout.call_deferred())
		var browser := JavaScriptBridge.get_interface("window")
		browser.addEventListener("resize", web_resize_callback)
		browser.visualViewport.addEventListener("resize", web_resize_callback)
	backdrop.texture = SPLASH_ART
	layout()
	start_button.grab_focus()

func _exit_tree() -> void:
	if web_resize_callback != null:
		var browser := JavaScriptBridge.get_interface("window")
		browser.removeEventListener("resize", web_resize_callback)
		browser.visualViewport.removeEventListener("resize", web_resize_callback)

func layout() -> void:
	var art_size := backdrop.texture.get_size()
	var displayed := art_size * minf(size.x / art_size.x, size.y / art_size.y)
	var origin := (size - displayed) * .5

	var start_width := displayed.x * .414
	var start_height := start_width * START_ART.get_height() / START_ART.get_width()
	start_button.custom_minimum_size.y = start_height
	start_button.size = Vector2(start_width, start_height)
	start_button.position = origin + Vector2((displayed.x - start_width) * .5,
		displayed.y * .828 - start_height * .5)

	var menu_width := displayed.x * .91
	var gap := roundi(displayed.x * .01)
	var button_width := (menu_width - 3 * gap) / 4.0
	var button_height := button_width * PLAY_ART.get_height() / PLAY_ART.get_width()
	menu.add_theme_constant_override("separation", gap)
	for item: Button in menu.get_children():
		item.custom_minimum_size.y = button_height
	menu.size = Vector2(menu_width, button_height)
	menu.position = origin + Vector2((displayed.x - menu_width) * .5,
		displayed.y * .883 - button_height * .5)
	var safe: Rect2 = SafeArea.measure(size)[0]
	scroll.offset_left = safe.position.x
	scroll.offset_top = safe.position.y
	scroll.offset_right = safe.end.x - size.x
	scroll.offset_bottom = safe.end.y - size.y
	if is_instance_valid(full_map):
		var fitted := Vector2(16, 9) * minf(safe.size.x / 16.0, safe.size.y / 9.0)
		full_map.custom_minimum_size = fitted
		panel.custom_minimum_size.x = fitted.x
	else:
		panel.custom_minimum_size.x = minf(safe.size.x * .84, 1000.0)

func make_button(parent: Node, caption: String, action: Callable, art: Texture2D = null) -> Button:
	var button := Button.new()
	button.text = caption.to_upper()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 72
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 34)
	button.add_theme_color_override("font_color", Color("#ffe5b2"))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		if art and state != "focus":
			var texture_frame := StyleBoxTexture.new()
			texture_frame.texture = art
			if state == "hover":
				texture_frame.modulate_color = Color(1.15, 1.15, 1.15)
			elif state == "pressed":
				texture_frame.modulate_color = Color(.82, .82, .82)
			button.add_theme_stylebox_override(state, texture_frame)
			continue
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color("#371727") if state == "normal" else Color("#5a2638")
		frame.border_color = Color("#efa961")
		frame.set_border_width_all(3)
		frame.set_corner_radius_all(18)
		frame.content_margin_left = 14
		frame.content_margin_right = 14
		if state == "focus":
			frame.draw_center = false
			frame.border_color = Color("#fff0bf")
		elif state == "disabled":
			frame.bg_color = Color("#342936")
			frame.border_color = Color("#77606d")
		button.add_theme_stylebox_override(state, frame)
	if art:
		button.add_theme_font_size_override("font_size", 1)
		for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(color_name, Color.TRANSPARENT)
	parent.add_child(button)
	button.pressed.connect(func():
		Audio.play(&"ui")
		action.call()
	)
	return button

func show_menu() -> void:
	Audio.play_stage_music(null, preload("res://audio/music/title_loop.wav"))
	backdrop.texture = MENU_ART
	start_button.hide()
	menu.show()
	layout()
	menu.get_child(0).grab_focus()

func open_panel(heading: String) -> void:
	full_map = null
	if not overlay.visible:
		active_menu_button = get_viewport().gui_get_focus_owner() as Button
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	menu.hide()
	overlay.show()
	add_text(heading, 48)
	layout()

func add_text(text: String, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#ffe5b2"))
	panel.add_child(label)

func show_islands() -> void:
	open_panel("Mapa das ilhas")
	panel.get_child(0).hide()
	var island_map := IslandMap.new()
	island_map.enable_back(close_panel)
	panel.add_child(island_map)
	full_map = island_map
	layout()
	island_map.focus_first()

func show_settings() -> void:
	open_panel("Configurações")
	add_setting("Gráficos", "video", "perfil", ["Baixo", "Médio", "Alto"], 1)
	add_setting("Tremor de câmera", "video", "tremor_reduzido", ["Normal", "Reduzido"], false)
	add_setting("Tamanho dos controles", "toque", "tamanho", ["80%", "100%", "125%"], 1)
	add_setting("Opacidade dos controles", "toque", "opacidade", ["40%", "65%", "85%", "100%"], 3)
	add_setting("Direcional", "toque", "canhoto", ["Esquerda", "Direita"], false)
	add_back_button()

func add_setting(name_text: String, section: String, key: String, values: Array, default_value: Variant) -> void:
	var index := clampi(int(Save.data.get_value(section, key, default_value)), 0, values.size() - 1)
	make_button(panel, "%s · %s" % [name_text, values[index]], func():
		var next := (index + 1) % values.size()
		Save.write(section, key, bool(next) if default_value is bool else next)
		Save.flush()
		var focused := get_viewport().gui_get_focus_owner()
		var row := focused.get_index() if focused and focused.get_parent() == panel else 1
		show_settings()
		panel.get_child(row).grab_focus()
	)

func show_help() -> void:
	open_panel("Como jogar")
	add_text(CONTROLS, 30)
	add_back_button()

func add_back_button() -> void:
	make_button(panel, "Voltar", close_panel).grab_focus()

func close_panel() -> void:
	overlay.hide()
	menu.show()
	if active_menu_button:
		active_menu_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and overlay.visible:
		close_panel()
		get_viewport().set_input_as_handled()
