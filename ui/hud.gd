extends CanvasLayer

const AirMotion = preload("res://player/states/air_motion.gd")
const Pad = preload("res://ui/touch_pad.gd")
const StatusView = preload("res://ui/hud_status.gd")
const PauseMenu = preload("res://ui/pause_menu.gd")
const Style = preload("res://ui/hud_style.gd")
const SafeArea = preload("res://ui/safe_area.gd")
const BossBar = preload("res://ui/boss_bar.gd")
enum InputKind { TOUCH, KEY, PAD }
var hint_commands: Array = []
var input_kind := InputKind.KEY
const GARDEN_HINTS := [
	[&"run", -4.0, -1.2, ["Direcional [→] para correr", "[D] ou [→] para correr", "Analógico [→] para correr"]],
	[&"double", -.4, 4.2, ["[Pulo] duas vezes para ir mais alto", "[Espaço] duas vezes para ir mais alto", "[Botão inferior] duas vezes para ir mais alto"]],
	[&"stomp", 9.6, 13.5, ["[Pulo] e caia sobre o slime", "[Espaço] e caia sobre o slime", "[Botão inferior] e caia sobre o slime"]],
]
const CONTEXT_HINTS := {
	&"roll": ["[Rolo] para atacar", "[X] para rolar e atacar", "[Botão esquerdo] para rolar e atacar"],
	&"wall": ["[Pulo] junto à parede para saltar", "[Espaço] junto à parede para saltar", "[Botão inferior] junto à parede para saltar"],
	&"ledge": ["[Pulo] para subir da borda", "[Espaço] para subir da borda", "[Botão inferior] para subir da borda"],
	&"vine": ["Direcional [↑] para agarrar o cipó", "[↑] para agarrar o cipó", "Direcional [↑] para agarrar o cipó"],
	&"pound": ["No ar, direcional [↓] para o impacto vertical", "No ar, [S] ou [↓] para o impacto vertical", "No ar, direcional [↓] para o impacto vertical"],
	&"sprint": ["Segure [Rolo] correndo para disparar", "Segure [X] correndo para disparar", "Segure [Botão esquerdo] correndo para disparar"],
	&"spin": ["No ar, [Rolo] gira e quica até nos espinhos", "No ar, [X] gira e quica até nos espinhos", "No ar, [Botão esquerdo] gira e quica até nos espinhos"],
	&"kick": ["Pise no casco e depois encoste para chutar", "Pise no casco e depois encoste para chutar", "Pise no casco e depois encoste para chutar"],
	&"lantern": ["Pule e bata a cabeça na lanterna", "Pule e bata a cabeça na lanterna", "Pule e bata a cabeça na lanterna"],
	&"switch": ["Pise no Botão do Sol e corra!", "Pise no Botão do Sol e corra!", "Pise no Botão do Sol e corra!"],
	&"cannon": ["[Pulo] para disparar", "[Espaço] para disparar", "[Botão inferior] para disparar"],
	&"burrow": ["Direcional [↓] para entrar na toca", "[S] ou [↓] para entrar na toca", "Direcional [↓] para entrar na toca"],
	&"glide": ["Segure [Pulo] ao cair para planar", "Segure [Espaço] ao cair para planar", "Segure [Botão inferior] ao cair para planar"],
}
const ICON_HINT := preload("res://ui/hud_art/icon_hint.svg")
const ICON_FLAG := preload("res://ui/hud_art/icon_flag.svg")
const ICON_COIN := preload("res://ui/hud_art/icon_coin.svg")
const ICON_MEDAL := preload("res://ui/hud_art/icon_medal.svg")
const NoticeCard := preload("res://ui/notice_card.gd")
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
var boss_bar: BossBar
var notice := NoticeCard.new()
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
	Game.chain_reward.connect(show_chain_reward)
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
	reserve_button.add_theme_constant_override("icon_max_width", 48)
	reserve_button.focus_mode = Control.FOCUS_NONE
	reserve_button.tooltip_text = "Usar o poder reservado"
	Powers.reserve_changed.connect(refresh_reserve)
	refresh_reserve()
	safe.add_child(pause_menu)
	pause_menu.setup(get_parent(), pad, status_view, toggle_pause)
	safe.add_child(notice)
	notice.icon.texture = ICON_FLAG
	notice.text = "Checkpoint ativado"
	warm_checkpoint_notice()
	Game.checkpoint_activated.connect(show_checkpoint)
	for candidate in get_tree().get_nodes_in_group("arena_boss"):
		if get_parent().is_ancestor_of(candidate):
			boss_bar = BossBar.new()
			safe.add_child(boss_bar)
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
	var dpi := DisplayServer.screen_get_dpi(DisplayServer.window_get_current_screen())
	var touch_pixels := 44.0 if OS.has_feature("web") else 9.0 * maxi(dpi, 96) / 25.4
	pad.minimum_target = ceilf(touch_pixels * pixel)
	# Notices live between the status panel and the pause button, or below both in portrait.
	var left := 16.0 * unit if portrait else status.position.x + status.size.x * status_scale + 14.0 * unit
	var right := safe.size.x - (16.0 * unit if portrait else maxf(64.0 * unit, pad.minimum_target) + 32.0 * unit)
	notice.position.y = status.position.y + status.size.y * status_scale + 24.0 * pixel if portrait else 18.0 * unit
	notice.fit((left + right) * .5, right - left, ceili(maxf(30.0 * unit, 14.0 * pixel)))
	if is_instance_valid(boss_bar):
		# Down between the controls, over the rock: the fight never passes there.
		var bar_height := maxf(66.0 * unit, 26.0 * pixel)
		var bar_width := minf(maxf(430.0 * unit, 190.0 * pixel), safe.size.x - 32.0 * unit)
		var floor_y := safe.size.y - 14.0 * unit
		if portrait:
			floor_y -= 260.0 * maxf(unit, pad.minimum_target / 96.0)
		boss_bar.size = Vector2(bar_width, bar_height)
		boss_bar.rest = Vector2((safe.size.x - bar_width) * .5, floor_y - bar_height)
		boss_bar.settle()
	reserve_button.add_theme_font_size_override("font_size", ceili(maxf(30.0, 12.0 * pixel)))
	reserve_button.custom_minimum_size = Vector2(pad.minimum_target, maxf(74.0 * unit, pad.minimum_target))
	reserve_button.position = status.position + Vector2.DOWN * (status.size.y + 8.0) * status_scale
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
	boss_bar.show_health(current, boss.active and current > 0)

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
		reserve_button.text = Powers.DETAILS[power][0]
		reserve_button.icon = status_view.POWER_ICONS[Powers.DETAILS[power][2]]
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
	show_notice("%s\n%s" % [details[0], details[1]], 3.0, status_view.POWER_ICONS[details[2]])

func show_medal(found: int, total: int) -> void:
	if found == total:
		player.health.crystal_guard = true
		show_notice("Todas as medalhas!\nVida cheia e Casca de Cristal", 2.8, ICON_MEDAL)
	else:
		show_notice("Medalha do Sol  %d/%d" % [found, total], 1.8, ICON_MEDAL)

func show_coin_reward(healed: bool) -> void:
	if healed:
		show_notice("%d moedas\nVocê ganhou um coração" % Game.COINS_PER_REWARD, 1.8, ICON_COIN)
	else:
		player.health.crystal_guard = true
		show_notice("%d moedas\nVocê ganhou uma Casca de Cristal" % Game.COINS_PER_REWARD, 1.8, ICON_COIN)

func show_chain_reward(healed: bool) -> void:
	if healed:
		show_notice("Sequência perfeita!\nVocê ganhou um coração", 1.8, ICON_MEDAL)
	else:
		player.health.crystal_guard = true
		show_notice("Sequência perfeita!\nVocê ganhou uma Casca de Cristal", 1.8, ICON_MEDAL)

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
			message = "Checkpoint ativado\nEmpatado com o seu recorde"
		else:
			var seconds := ("%.1f" % absf(delta)).replace(".", ",")
			message = "Checkpoint ativado\n%s s %s do seu recorde" % [seconds, "à frente" if delta < 0 else "atrás"]
	show_notice(message, 2.0, ICON_FLAG)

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
	if not hint_seen(&"kick") and near_hint_target(&"kick_shell", 3.6) and context_hint(&"kick"):
		return
	if not hint_seen(&"spin") and near_hint_target(&"spiked", 4.0) and context_hint(&"spin"):
		return
	if not hint_seen(&"sprint") and hint_seen(&"roll") and player.is_rolling() and context_hint(&"sprint"):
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
	show_notice(commands[input_kind], 3.2, ICON_HINT, true)
	hint_commands = commands
	return true

func show_power_loss(power: StringName) -> void:
	show_notice("Poder perdido\n" + str(Powers.DETAILS[power][0]), 2.0, status_view.POWER_ICONS[Powers.DETAILS[power][2]])

func show_notice(message: String, seconds: float, icon: Texture2D, hint := false) -> void:
	hint_commands = []
	notice.icon.texture = icon
	notice.is_hint = hint
	notice.text = message
	if notice_tween:
		notice_tween.kill()
	notice.modulate.a = 1
	notice.show()
	notice.appear()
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
	notice.hide()
	get_tree().paused = pause_menu.visible
	Audio.paused_mix = pause_menu.visible
	Save.flush()
	reserve_button.visible = not pause_menu.visible and Powers.reserved_power != &""
	pad.release_all()
	pad.set_process_input(not pause_menu.visible)
	pause_menu.update_profile()
	if pause_menu.visible:
		pause_menu.open()
		pause_menu.resume.grab_focus()
func finish() -> void:
	notice.hide()
	reserve_button.hide()
	pause_menu.show_result()
	layout()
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
	if notice.visible and not hint_commands.is_empty() and notice.text != hint_commands[input_kind]:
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
