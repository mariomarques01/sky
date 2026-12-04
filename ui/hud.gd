extends CanvasLayer
const Pad = preload("res://ui/touch_pad.gd")
enum InputKind { TOUCH, KEY, PAD }
var hint_commands: Array = []
var input_kind := InputKind.KEY
const GARDEN_HINTS := [
	[&"run", -4.0, -1.2, ["Direcional à direita para correr", "D ou seta direita para correr", "Analógico à direita para correr"]],
	[&"double", -.4, 4.2, ["Toque Pulo duas vezes", "Espaço ou W duas vezes", "Botão inferior duas vezes"]],
	[&"stomp", 9.6, 13.5, ["Toque Pulo e caia sobre o slime", "Espaço ou W e caia sobre o slime", "Botão inferior e caia sobre o slime"]],
]
const CONTEXT_HINTS := {
	&"roll": ["Toque Rolo para atacar", "Aperte X para rolar", "Botão esquerdo para rolar"],
	&"wall": ["Toque Pulo junto à parede", "Espaço ou W junto à parede", "Botão inferior junto à parede"],
	&"ledge": ["Toque Pulo para subir da borda", "Espaço ou W para subir da borda", "Botão inferior para subir da borda"],
	&"vine": ["Direcional para cima para agarrar o cipó", "Seta para cima para agarrar o cipó", "Direcional para cima para agarrar o cipó"],
	&"pound": ["Direcional para baixo no ar para impacto vertical", "S ou seta para baixo no ar para impacto vertical", "Direcional para baixo no ar para impacto vertical"],
	&"glide": ["Segure Pulo ao cair para planar", "Segure Espaço ou W ao cair para planar", "Segure o botão inferior ao cair para planar"],
}
var safe := Control.new()
var web_resize_callback: JavaScriptObject
var web_safe_area_observer: JavaScriptObject
const STATUS = preload("res://ui/hud_art/status.png")
const HEART = preload("res://ui/hud_art/heart.png")
const PAUSE = preload("res://ui/hud_art/pause.png")

var status := TextureRect.new()
var hearts: Array[TextureRect] = []
var totals: Array[Label] = []
var treasure_label := Label.new()
var active_items := HBoxContainer.new()
var feather_icon := TextureRect.new()
var feather_timer := Label.new()
var shell_icon := TextureRect.new()
@onready var player := _find_player()
func _find_player() -> CharacterBody3D:
	var path: NodePath = Game.level.player
	return get_parent().get_node(path if not path.is_empty() else NodePath("Player")) as CharacterBody3D
var power_icons := HBoxContainer.new()
var power_menu := Label.new()
var reserve_button := Button.new()
var pause_button := TextureButton.new()
var pad := Pad.new()
var touch_visibility_overridden := false
var modal := ColorRect.new()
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
var boss_bar: ProgressBar
var notice := Label.new()
var result := Label.new()
var restart := Button.new()
var next_level := Button.new()
var map_button := Button.new()
var island_map := VBoxContainer.new()
var island_buttons: Array[Button] = []
var help := Label.new()
var help_button := Button.new()
const POWER_ICONS := {
	"ears": preload("res://ui/powers/ears.svg"),
	"jump": preload("res://ui/powers/jump.svg"),
	"dig": preload("res://ui/powers/dig.svg"),
	"magnet": preload("res://ui/powers/magnet.svg"),
}
const CONTROLS := """Mover · Direcional / A, D ou ← →
Pular · Pulo / Espaço ou W
Repita Pulo no ar. O Salto Dourado dá o terceiro.
Rolar · Rolo / X
Agachar ou deslizar ao correr · Direcional para baixo / S ou ↓
Parede · Encoste no ar e aperte Pulo
Canhão · Aperte Pulo para disparar
Cipó · Segure ↑ no ar para agarrar e aperte Pulo para soltar
Impacto vertical · No ar, direcional para baixo / S ou ↓
Reserva · Toque no item / R
Agache ao pegar uma cenoura para guardá-la."""
var counter_tweens: Dictionary = {}
var notice_tween: Tween
var stack := VBoxContainer.new()

func panel(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(radius)
	return box
func label_style(label: Label, px: int, color: Color) -> void:
	label.add_theme_font_override("font",preload("res://ui/fonts/hud.ttf"))
	label.add_theme_font_size_override("font_size",px)
	label.modulate = color
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_color_override("font_outline_color",Color("#362b31"))
func button(b: Button, caption: String, callback: Callable) -> void:
	b.add_theme_font_override("font",preload("res://ui/fonts/hud.ttf"))
	b.text = caption
	b.custom_minimum_size = Vector2(0,74)
	b.add_theme_font_size_override("font_size",32)
	b.add_theme_stylebox_override("normal",panel(Color("#23252fee"),Color("#e4a545"),16))
	b.pressed.connect(callback)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(safe)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(status)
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
	Powers.revoked.connect(show_power_loss)
	Powers.reset.connect(refresh_powers)
	Powers.carrot_eaten.connect(show_power_notice)
	for x in [241, 387, 527]:
		var label := Label.new()
		status.add_child(label)
		label.position = Vector2(x, 120)
		label_style(label, 29, Color("#ffe06e"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		totals.append(label)
	status.add_child(treasure_label)
	treasure_label.position = Vector2(164, 184)
	treasure_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_style(treasure_label, 32, Color("#ecddff"))
	Game.collected.connect(update_treasure_label)
	status.add_child(active_items)
	active_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_items.position = Vector2(164, 222)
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
	label_style(feather_timer, 32, Color("#eafff9"))
	active_items.hide()
	safe.add_child(pause_button)
	pause_button.texture_normal = PAUSE
	pause_button.ignore_texture_size = true
	pause_button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	pause_button.tooltip_text = "Pausar"
	pause_button.pressed.connect(toggle_pause)
	get_window().focus_exited.connect(pad.release_all)
	safe.add_child(pad)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Web play keeps the virtual controls available even when the browser reports no touchscreen.
	pad.visible = OS.has_feature("web") or OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		input_kind = InputKind.TOUCH
	pad.resized.connect(pad.layout)
	safe.add_child(reserve_button)
	button(reserve_button, "", use_reserve)
	reserve_button.focus_mode = Control.FOCUS_NONE
	Powers.reserve_changed.connect(refresh_reserve)
	refresh_reserve()
	safe.add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.color = Color("#14151edc")
	var center := CenterContainer.new()
	var scroll := ScrollContainer.new()
	modal.add_child(scroll)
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
	label_style(title,52,Color("#ffe4a7"))
	stack.add_child(resume)
	button(resume,"Continuar",toggle_pause)
	stack.add_child(profile)
	button(profile,"",cycle_profile)
	stack.add_child(shake_button)
	button(shake_button, "", toggle_camera_shake)
	update_shake_button()
	stack.add_child(size_button)
	button(size_button, "", change_size)
	stack.add_child(opacity_button)
	button(opacity_button, "", change_opacity)
	stack.add_child(side_button)
	button(side_button, "", change_side)
	size_index = clampi(int(Save.data.get_value("toque", "tamanho", 1)), 0, SIZES.size()-1)
	opacity_index = clampi(int(Save.data.get_value("toque", "opacidade", 3)), 0, OPACITIES.size()-1)
	pad.left_handed = bool(Save.data.get_value("toque", "canhoto", false))
	apply_touch_settings()
	stack.add_child(help_button)
	button(help_button, "Como jogar", show_help)
	stack.add_child(help)
	label_style(help, 26, Color.WHITE)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.text = CONTROLS
	help.hide()
	stack.add_child(power_menu)
	label_style(power_menu, 27, Color("#ffe5a2"))
	power_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refresh_powers()
	stack.add_child(result)
	label_style(result, 36, Color.WHITE)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.hide()
	stack.add_child(restart)
	button(restart,"Reiniciar fase",Scenes.restart)
	stack.add_child(map_button)
	button(map_button, "Mapa das ilhas", show_island_map)
	stack.add_child(island_map)
	island_map.add_theme_constant_override("separation", 0)
	for index in Scenes.ISLANDS.size():
		if index > 0:
			var path := Label.new()
			path.text = "│"
			path.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label_style(path, 24, Color("#e4a545"))
			island_map.add_child(path)
		var island := Button.new()
		island_map.add_child(island)
		button(island, "", Scenes.travel.bind(index))
		island_buttons.append(island)
	island_map.hide()
	stack.add_child(next_level)
	button(next_level, "Próxima fase", Scenes.advance)
	next_level.hide()
	menu_buttons = [resume, profile, shake_button, size_button, opacity_button, side_button, restart, next_level, map_button, help_button]
	menu_buttons.append_array(island_buttons)
	modal.hide()
	safe.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.text = "Checkpoint ativado"
	label_style(notice, 38, Color("#ffe4a7"))
	notice.add_theme_stylebox_override("normal", panel(Color("#182231e8"), Color.TRANSPARENT, 14))
	warm_checkpoint_notice()
	Game.checkpoint_activated.connect(show_checkpoint)
	Game.collected.connect(pulse_counter)
	for candidate in get_tree().get_nodes_in_group("arena_boss"):
		if get_parent().is_ancestor_of(candidate):
			boss_bar = ProgressBar.new()
			safe.add_child(boss_bar)
			boss_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
			boss_bar.offset_left = -150
			boss_bar.offset_right = 150
			boss_bar.offset_top = 66
			boss_bar.offset_bottom = 90
			boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			boss_bar.show_percentage = false
			boss_bar.max_value = candidate.MAX_HEALTH
			boss_bar.hide()
			candidate.health_changed.connect(update_boss_health.bind(candidate))
			break
	Game.changed.connect(refresh)
	Game.finished.connect(finish)
	get_viewport().size_changed.connect(layout)
	if OS.has_feature("web"):
		web_resize_callback = JavaScriptBridge.create_callback(func(_args): layout.call_deferred())
		var browser := JavaScriptBridge.get_interface("window")
		browser.addEventListener("resize", web_resize_callback)
		browser.visualViewport.addEventListener("resize", web_resize_callback)
		var guide = browser.document.getElementById("skybound-safe-area")
		if guide != null:
			web_safe_area_observer = JavaScriptBridge.create_object("ResizeObserver", web_resize_callback)
			web_safe_area_observer.observe(guide)
	fade_in()
	layout()
	refresh()
func _exit_tree() -> void:
	if web_resize_callback != null:
		var browser := JavaScriptBridge.get_interface("window")
		browser.removeEventListener("resize", web_resize_callback)
		browser.visualViewport.removeEventListener("resize", web_resize_callback)
		if web_safe_area_observer != null:
			web_safe_area_observer.unobserve(browser.document.getElementById("skybound-safe-area"))

func layout() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var window_size := Vector2(DisplayServer.window_get_size())
	safe.position = Vector2.ZERO
	safe.size = visible_size
	if OS.has_feature("web"):
		var region = JavaScriptBridge.eval("""(() => {
			const guide = document.getElementById("skybound-safe-area");
			const canvas = document.getElementById("canvas");
			if (!guide || !canvas) return "";
			const bounds = guide.getBoundingClientRect();
			const frame = canvas.getBoundingClientRect();
			const viewport = window.visualViewport;
			const left = Math.max(bounds.left, frame.left, viewport.offsetLeft);
			const top = Math.max(bounds.top, frame.top, viewport.offsetTop);
			const right = Math.min(bounds.right, frame.right, viewport.offsetLeft + viewport.width);
			const bottom = Math.min(bounds.bottom, frame.bottom, viewport.offsetTop + viewport.height);
			if (right <= left || bottom <= top) return "";
			if (canvas.classList.contains("skybound-rotated")) {
				return JSON.stringify([(top - frame.top) / frame.height, (frame.right - right) / frame.width,
					(bottom - top) / frame.height, (right - left) / frame.width, frame.height, frame.width]);
			}
			return JSON.stringify([(left - frame.left) / frame.width, (top - frame.top) / frame.height,
				(right - left) / frame.width, (bottom - top) / frame.height, frame.width, frame.height]);
		})()""")
		if region is String and not region.is_empty():
			var rectangle = JSON.parse_string(region)
			if rectangle is Array and rectangle.size() == 6:
				window_size = Vector2(rectangle[4], rectangle[5])
				safe.position = Vector2(rectangle[0], rectangle[1]) * visible_size
				safe.size = Vector2(rectangle[2], rectangle[3]) * visible_size
	elif OS.has_feature("mobile"):
		var window := Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())
		var rect := DisplayServer.get_display_safe_area().intersection(window)
		var screen := Vector2(DisplayServer.window_get_size())
		if screen.x>0 and rect.has_area():
			safe.position = Vector2(rect.position - window.position)*visible_size/screen
			safe.size = Vector2(rect.size)*visible_size/screen
	var unit := minf(safe.size.x / 1280.0, safe.size.y / 590.0)
	status.position = Vector2(16, 15) * unit
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		window_size = visible_size
	var pixels_to_ui := visible_size / window_size.max(Vector2.ONE)
	var pixel := maxf(pixels_to_ui.x, pixels_to_ui.y)
	var portrait := safe.size.x < safe.size.y
	var status_scale := maxf(.555 * unit, pixel * 9.0 / 29.0)
	status.scale = Vector2.ONE * status_scale
	var notice_width := minf(safe.size.x - 32.0 * unit, maxf(760.0, 260.0 * pixel))
	notice.offset_left = -notice_width * .5
	notice.offset_right = notice_width * .5
	notice.offset_top = status.position.y + 270.0 * status_scale + 38.0 * pixel if portrait else 24.0 * unit
	notice.add_theme_font_size_override("font_size", ceili(maxf(38.0, 14.0 * pixel)))
	stack.custom_minimum_size.x = minf(maxf(520.0, 255.0 * pixel), maxf(safe.size.x - 32.0, 0.0))
	title.add_theme_font_size_override("font_size", ceili(maxf(52.0, 17.0 * pixel)))
	help.add_theme_font_size_override("font_size", ceili(maxf(26.0, 12.0 * pixel)))
	power_menu.add_theme_font_size_override("font_size", ceili(maxf(27.0, 12.0 * pixel)))
	result.add_theme_font_size_override("font_size", ceili(maxf(36.0, 13.0 * pixel)))
	var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
	var touch_pixels := 44.0 if OS.has_feature("web") else 9.0 * maxi(dpi, 96) / 25.4
	pad.minimum_target = ceilf(touch_pixels * pixel)
	reserve_button.add_theme_font_size_override("font_size", ceili(maxf(30.0, 12.0 * pixel)))
	reserve_button.custom_minimum_size = Vector2(pad.minimum_target, maxf(74.0 * unit, pad.minimum_target))
	reserve_button.position = status.position + Vector2.DOWN * 270.0 * status_scale
	reserve_button.reset_size()
	for item in menu_buttons:
		item.add_theme_font_size_override("font_size", ceili(maxf(32.0, 13.0 * pixel)))
		item.custom_minimum_size.y = maxf(74.0, pad.minimum_target)
	var pause_diameter := 64.0 * unit * (1.25 if portrait else 1.0)
	pause_diameter = maxf(pause_diameter, pad.minimum_target)
	pause_button.size = Vector2.ONE * pause_diameter
	pause_button.position = Vector2(safe.size.x - pause_diameter - 16 * unit, 15 * unit)
	pad.size = safe.size
	pad.layout()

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

func _process(_delta: float) -> void:
	if is_instance_valid(player):
		show_context_hints()
	var feather_seconds := ceili(player.wind_feather_time)
	feather_icon.visible = feather_seconds > 0
	feather_timer.visible = feather_icon.visible
	shell_icon.visible = player.health.crystal_guard
	active_items.visible = feather_icon.visible or shell_icon.visible
	if feather_icon.visible:
		feather_timer.text = "%d s" % feather_seconds

func update_treasure_label(_kind := 0) -> void:
	treasure_label.text = "Tesouros · %s" % Game.treasure_progress()

func refresh() -> void:
	power_menu.visible = not Game.complete and power_icons.get_child_count() > 0
	update_treasure_label()
	for index in hearts.size():
		hearts[index].modulate = Color.WHITE if index < Game.health else Color(.33, .30, .35, .73)
	totals[0].text = "%03d" % Game.counts[0]
	totals[1].text = "%02d" % Game.counts[1]
	totals[2].text = str(Game.counts[2])
func update_boss_health(current: int, boss: Node) -> void:
	boss_bar.value = current
	boss_bar.visible = boss.active and current > 0

func pulse_counter(kind: int) -> void:
	if counter_tweens.has(kind):
		counter_tweens[kind].kill()
	var label := totals[kind]
	label.pivot_offset = label.size * .5
	label.scale = Vector2.ONE * 1.32
	var tween := create_tween()
	counter_tweens[kind] = tween
	tween.tween_property(label, "scale", Vector2.ONE, .22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func warm_checkpoint_notice() -> void:
	if DisplayServer.get_name() == "headless":
		notice.hide()
		return
	notice.modulate.a = 0.0
	notice.show()
	for frame in 2:
		await RenderingServer.frame_post_draw
	if not notice_tween:
		notice.hide()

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

func refresh_reserve() -> void:
	var power := Powers.reserved_power
	reserve_button.visible = power != &"" and not Game.complete
	if reserve_button.visible:
		reserve_button.text = "Reserva · %s" % Powers.DETAILS[power][0]
		reserve_button.reset_size()

func use_reserve() -> void:
	if get_tree().paused or Game.complete:
		return
	var power := Powers.use_reserve()
	if power != &"":
		player.visual.celebrate_power(power)
		show_power_notice(power)
		Audio.play(&"carrot")

func show_power_notice(power: StringName) -> void:
	var details: Array = Powers.DETAILS[power]
	show_notice("%s\n%s" % [details[0], details[1]], 3.0)

func show_checkpoint() -> void:
	var delta := Game.checkpoint_delta
	var message := "Checkpoint ativado"
	if not is_nan(delta):
		if absf(delta) < .05:
			message = "Checkpoint · empatado"
		else:
			var seconds := ("%.1f" % absf(delta)).replace(".", ",")
			message = "Checkpoint · %s s %s" % [seconds, "à frente" if delta < 0 else "atrás"]
	show_notice(message, 2.0)

func show_context_hints() -> void:
	if Game.complete or modal.visible:
		return
	var garden := Game.level.save_section == "Jardins"
	var x := player.position.x
	if garden and x >= -10.2 and x <= -7.0 and (not notice.visible or not hint_commands.is_empty()):
		if context_hint(&"roll"):
			return
	if notice.visible:
		return
	if is_instance_valid(player.ledge) and context_hint(&"ledge"):
		return
	if player.wall_time > 0.0 and context_hint(&"wall"):
		return
	if not player.is_on_floor() and player.velocity.y < 0 and Powers.has(&"orelhas") and context_hint(&"glide"):
		return
	if player.air_move in [&"PoundWindup", &"GroundPound"] and context_hint(&"pound"):
		return
	if not hint_seen(&"pound") and near_hint_target(&"slam_target", 1.7) and context_hint(&"pound"):
		return
	if not hint_seen(&"vine") and near_hint_target(&"swing_vine", 2.0) and context_hint(&"vine"):
		return
	if not hint_seen(&"roll") and (player.is_rolling() or near_hint_target(&"crawler", 2.1)) and context_hint(&"roll"):
		return
	if garden:
		for hint: Array in GARDEN_HINTS:
			if x >= hint[1] and x <= hint[2] and context_hint(hint[0], hint[3]):
				return

func near_hint_target(group: StringName, distance: float) -> bool:
	for target: Node3D in get_tree().get_nodes_in_group(group):
		if player.global_position.distance_squared_to(target.global_position) <= distance * distance:
			return true
	return false

func hint_section() -> String:
	return "Dicas" + Game.level.save_section

func hint_seen(id: StringName) -> bool:
	return bool(Save.data.get_value(hint_section(), String(id), false))

func context_hint(id: StringName, commands: Array = []) -> bool:
	if not Save.claim(hint_section(), String(id)):
		return false
	if commands.is_empty():
		commands = CONTEXT_HINTS[id]
	Save.schedule_flush()
	show_notice(commands[input_kind], 2.6)
	hint_commands = commands
	return true

func show_power_loss(power: StringName) -> void:
	refresh_powers()
	show_notice("Poder perdido · " + str(Powers.DETAILS[power][0]), 2.0)

func show_notice(message: String, seconds: float) -> void:
	hint_commands = []
	notice.text = message
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if notice_tween:
		notice_tween.kill()
	notice.modulate.a = 1
	notice.show()
	notice_tween = create_tween()
	notice_tween.tween_interval(seconds)
	notice_tween.tween_property(notice, "modulate:a", 0.0, .3)
	notice_tween.tween_callback(notice.hide)

func cycle_profile() -> void:
	Audio.play(&"ui")
	var world := get_parent()
	var q := (int(world.get("quality"))+1)%3
	world.call("set_quality",q)
	Save.write("video","perfil",q)
	update_profile()
func update_profile() -> void:
	profile.text = "Gráficos · "+str(["Baixo","Médio","Alto"][int(get_parent().get("quality"))])
func toggle_camera_shake() -> void:
	var reduced := not bool(Save.data.get_value("video", "tremor_reduzido", false))
	Save.write("video", "tremor_reduzido", reduced)
	var camera := get_viewport().get_camera_3d()
	if camera and "reduced_shake" in camera:
		camera.reduced_shake = reduced
	update_shake_button()

func update_shake_button() -> void:
	shake_button.text = "Tremor de câmera · %s" % ("Reduzido" if Save.data.get_value("video", "tremor_reduzido", false) else "Normal")

func toggle_pause() -> void:
	if Game.complete:
		return
	if help.visible:
		show_help()
		return
	if island_map.visible:
		show_island_map()
		return
	Audio.play(&"ui")
	modal.visible = not modal.visible
	get_tree().paused = modal.visible
	Save.flush()
	title.text = Game.level.title
	reserve_button.visible = not modal.visible and Powers.reserved_power != &""
	pad.release_all()
	pad.set_process_input(not modal.visible)
	update_profile()
	if modal.visible: resume.grab_focus()
func finish() -> void:
	title.text = Game.level.completion_title
	for item in [resume, profile, shake_button, size_button, opacity_button, side_button, power_menu, help_button, help]:
		item.hide()
	notice.hide()
	reserve_button.hide()
	var seconds := floori(Game.run_time)
	result.text = "Tempo · %02d:%02d\nMoedas · %d\nRecorde de cristais dourados · %d\nTesouros · %s\nCenouras %s" % [
		seconds / 60, seconds % 60, Game.counts[1], Save.data.get_value(Game.level.save_section, "recorde", 0), Game.treasure_progress(), Powers.carrot_progress()]
	result.text += "\nEstrelas · %s" % Game.treasure_rating()
	if Game.goal_bonus > 0:
		result.text += "\nBônus de altura · +%d moedas" % Game.goal_bonus
	result.show()
	modal.show()
	pad.release_all()
	pad.set_process_input(false)
	update_profile()
	get_tree().paused = true
	next_level.visible = Game.level.next_island >= 0
	map_button.show()
	map_button.grab_focus()

func set_pause_options(enabled: bool) -> void:
	for item in [resume, profile, shake_button, size_button, opacity_button, side_button, restart]:
		item.visible = enabled
	power_menu.visible = enabled and power_icons.get_child_count() > 0

func show_help() -> void:
	help.visible = not help.visible
	set_pause_options(not help.visible)
	map_button.visible = not help.visible
	title.text = "Como jogar" if help.visible else Game.level.title
	help_button.text = "Voltar" if help.visible else "Como jogar"
	help_button.grab_focus()

func show_island_map() -> void:
	var opened := not island_map.visible
	island_map.visible = opened
	title.text = "Mapa das ilhas" if opened else (
		Game.level.completion_title if Game.complete else Game.level.title)
	if Game.complete:
		result.visible = not opened
		next_level.visible = not opened and Game.level.next_island >= 0
		restart.visible = not opened
	else:
		set_pause_options(not opened)
		help_button.visible = not opened
	map_button.text = ("Voltar ao resultado" if Game.complete else "Voltar à pausa") if opened else "Mapa das ilhas"
	for index in island_buttons.size():
		var island: Array = Scenes.ISLANDS[index]
		var stars := Game.treasure_stars() if Game.level.save_section == island[1] else clampi(
			int(Save.data.get_value(island[1], "estrelas", 0)), 0, 3)
		var unlocked := Scenes.is_island_unlocked(index)
		var progress := "★".repeat(stars) + "☆".repeat(3 - stars) if unlocked else "Bloqueada"
		island_buttons[index].text = "%s  ·  %s" % [island[0], progress]
		island_buttons[index].disabled = not unlocked or Game.level.save_section == island[1]
	map_button.grab_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		input_kind = InputKind.TOUCH
	elif event is InputEventKey and event.pressed:
		input_kind = InputKind.KEY
	elif event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value) > .35:
		input_kind = InputKind.PAD
	if notice.visible and not hint_commands.is_empty():
		notice.text = hint_commands[input_kind]
	if event.is_action_pressed("reserve"):
		use_reserve()
	if event.is_action_pressed("pause"): toggle_pause()
	if event.is_action_pressed("touch_toggle"):
		touch_visibility_overridden = true
		pad.release_all()
		pad.visible = not pad.visible
	if event is InputEventScreenTouch and event.pressed and not touch_visibility_overridden and not pad.visible:
		pad.show()
		if not modal.visible:
			pad.handle_touch(event)

func fade_in() -> void:
	var veil := ColorRect.new()
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color("#283f53")
	var fade := create_tween()
	fade.tween_property(veil,"modulate:a",0.0,.28)
	fade.tween_callback(veil.queue_free)
