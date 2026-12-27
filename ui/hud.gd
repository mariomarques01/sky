extends CanvasLayer

const AirMotion = preload("res://player/states/air_motion.gd")
const Pad = preload("res://ui/touch_pad.gd")
const StatusView = preload("res://ui/hud_status.gd")
const PauseMenu = preload("res://ui/pause_menu.gd")
const Style = preload("res://ui/hud_style.gd")
const CONTROLS = PauseMenu.CONTROLS
const SafeArea = preload("res://ui/safe_area.gd")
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
	&"lantern": ["Pule e bata a cabeça na lanterna", "Pule e bata a cabeça na lanterna", "Pule e bata a cabeça na lanterna"],
	&"switch": ["Pise no Botão do Sol e corra!", "Pise no Botão do Sol e corra!", "Pise no Botão do Sol e corra!"],
	&"cannon": ["Toque Pulo para disparar", "Espaço ou W para disparar", "Botão inferior para disparar"],
	&"burrow": ["Direcional para baixo para entrar na toca", "S ou seta para baixo para entrar na toca", "Direcional para baixo para entrar na toca"],
	&"glide": ["Segure Pulo ao cair para planar", "Segure Espaço ou W ao cair para planar", "Segure o botão inferior ao cair para planar"],
}
var safe := Control.new()
var status_view := StatusView.new()
var pause_menu := PauseMenu.new()
var web_resize_callback: JavaScriptObject
var web_safe_area_observer: JavaScriptObject
const PAUSE = preload("res://ui/hud_art/pause.png")

@onready var player := _find_player()
func _find_player() -> CharacterBody3D:
	var path: NodePath = Game.level.player
	return get_parent().get_node(path if not path.is_empty() else NodePath("Player")) as CharacterBody3D
var reserve_button := Button.new()
var pause_button := TextureButton.new()
var pad := Pad.new()
var touch_visibility_overridden := false
var boss_bar: ProgressBar
var notice := Label.new()
var notice_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(safe)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(status_view)
	status_view.setup(pause_menu.power_menu)
	Powers.revoked.connect(show_power_loss)
	Powers.carrot_eaten.connect(show_power_notice)
	Game.coin_reward.connect(show_coin_reward)
	Game.medal_found.connect(show_medal)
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
	Style.button(reserve_button, "", use_reserve)
	reserve_button.focus_mode = Control.FOCUS_NONE
	Powers.reserve_changed.connect(refresh_reserve)
	refresh_reserve()
	safe.add_child(pause_menu)
	pause_menu.setup(get_parent(), pad, status_view, toggle_pause)
	safe.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.text = "Checkpoint ativado"
	Style.label(notice, 38, Color("#ffe4a7"))
	notice.add_theme_stylebox_override("normal", Style.panel(Color("#182231e8"), Color.TRANSPARENT, 14))
	warm_checkpoint_notice()
	Game.checkpoint_activated.connect(show_checkpoint)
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
			boss_bar.add_theme_stylebox_override("background", Style.panel(Color("#2a1830"), Color("#e4a545"), 10))
			boss_bar.add_theme_stylebox_override("fill", Style.panel(Color("#d8325a"), Color("#ffcf7a"), 10))
			boss_bar.max_value = candidate.MAX_HEALTH
			boss_bar.hide()
			candidate.health_changed.connect(update_boss_health.bind(candidate))
			break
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
func _exit_tree() -> void:
	if web_resize_callback != null:
		var browser := JavaScriptBridge.get_interface("window")
		browser.removeEventListener("resize", web_resize_callback)
		browser.visualViewport.removeEventListener("resize", web_resize_callback)
		if web_safe_area_observer != null:
			web_safe_area_observer.unobserve(browser.document.getElementById("skybound-safe-area"))

func layout() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var metrics := SafeArea.measure(visible_size)
	var area: Rect2 = metrics[0]
	var window_size: Vector2 = metrics[1]
	safe.position = area.position
	safe.size = area.size
	var unit := minf(safe.size.x / 1280.0, safe.size.y / 590.0)
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		window_size = visible_size
	var pixels_to_ui := visible_size / window_size.max(Vector2.ONE)
	var pixel := maxf(pixels_to_ui.x, pixels_to_ui.y)
	var portrait := safe.size.x < safe.size.y
	status_view.layout(unit, pixel)
	var status := status_view.status
	var status_scale := status.scale.x
	var notice_width := minf(safe.size.x - 32.0 * unit, maxf(760.0, 260.0 * pixel))
	notice.offset_left = -notice_width * .5
	notice.offset_right = notice_width * .5
	notice.offset_top = status.position.y + 270.0 * status_scale + 38.0 * pixel if portrait else 24.0 * unit
	notice.add_theme_font_size_override("font_size", ceili(maxf(38.0, 14.0 * pixel)))
	var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
	var touch_pixels := 44.0 if OS.has_feature("web") else 9.0 * maxi(dpi, 96) / 25.4
	pad.minimum_target = ceilf(touch_pixels * pixel)
	reserve_button.add_theme_font_size_override("font_size", ceili(maxf(30.0, 12.0 * pixel)))
	reserve_button.custom_minimum_size = Vector2(pad.minimum_target, maxf(74.0 * unit, pad.minimum_target))
	reserve_button.position = status.position + Vector2.DOWN * 270.0 * status_scale
	reserve_button.reset_size()
	pause_menu.layout(safe, unit, pixel)
	var pause_diameter := 64.0 * unit * (1.25 if portrait else 1.0)
	pause_diameter = maxf(pause_diameter, pad.minimum_target)
	pause_button.size = Vector2.ONE * pause_diameter
	pause_button.position = Vector2(safe.size.x - pause_diameter - 16 * unit, 15 * unit)
	pad.size = safe.size
	pad.layout()

func _process(_delta: float) -> void:
	if is_instance_valid(player):
		show_context_hints()
		status_view.update_items(player)
func update_boss_health(current: int, boss: Node) -> void:
	boss_bar.value = current
	boss_bar.visible = boss.active and current > 0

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

func show_medal(found: int, total: int) -> void:
	if found == total:
		player.health.crystal_guard = true
		show_notice("Todas as medalhas! Vida cheia e Casca de Cristal", 2.8)
	else:
		show_notice("Medalha do Sol · %d/%d" % [found, total], 1.8)

func show_coin_reward(healed: bool) -> void:
	if healed:
		show_notice("%d moedas · +1 coração" % Game.COINS_PER_REWARD, 1.8)
	else:
		player.health.crystal_guard = true
		show_notice("%d moedas · Casca de Cristal" % Game.COINS_PER_REWARD, 1.8)

func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		return
	# A call or a notification should never cost the player a heart.
	if is_node_ready() and is_inside_tree() and not Game.complete and not get_tree().paused:
		toggle_pause()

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
	if Game.complete or pause_menu.visible:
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
	if player.air_move in [AirMotion.Move.POUND_WINDUP, AirMotion.Move.GROUND_POUND] and context_hint(&"pound"):
		return
	if not hint_seen(&"pound") and near_hint_target(&"slam_target", 1.7) and context_hint(&"pound"):
		return
	if is_instance_valid(player.cannon) and context_hint(&"cannon"):
		return
	if not hint_seen(&"switch") and near_hint_target(&"sun_switch", 3.0) and context_hint(&"switch"):
		return
	if not hint_seen(&"burrow") and near_hint_target(&"burrow", 1.5) and context_hint(&"burrow"):
		return
	if not hint_seen(&"lantern") and near_hint_target(&"lantern", 3.3) and context_hint(&"lantern"):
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

func toggle_pause() -> void:
	if Game.complete:
		return
	if pause_menu.help.visible:
		pause_menu.show_help()
		return
	Audio.play(&"pause")
	pause_menu.visible = not pause_menu.visible
	get_tree().paused = pause_menu.visible
	Audio.paused_mix = pause_menu.visible
	Save.flush()
	pause_menu.title.text = Game.level.title
	reserve_button.visible = not pause_menu.visible and Powers.reserved_power != &""
	pad.release_all()
	pad.set_process_input(not pause_menu.visible)
	pause_menu.update_profile()
	if pause_menu.visible: pause_menu.resume.grab_focus()
func finish() -> void:
	notice.hide()
	reserve_button.hide()
	pause_menu.show_result()
	pad.release_all()
	pad.set_process_input(false)
	get_tree().paused = true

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
		if not pause_menu.visible:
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
