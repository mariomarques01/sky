extends Node

const Calm = preload("res://tests/calm.gd")
const DustScript = preload("res://environment/effects/ground_dust.gd")
var failed := 0
@onready var world := $World
@onready var player := $World/Player as CharacterBody3D
func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ")+label)
	if not condition: failed += 1
func frames(count: int) -> void:
	for i in count: await get_tree().physics_frame

func check_gate_walk(action: StringName, destination: float, direction: float) -> void:
	var uninterrupted := true
	var previous_y := player.position.y
	Input.action_press(action)
	for frame in 120:
		await frames(1)
		uninterrupted = uninterrupted and player.is_on_floor() and not player.is_on_wall() \
			and absf(player.position.y - previous_y) < .10
		previous_y = player.position.y
		if (player.position.x - destination) * direction >= 0:
			break
	Input.action_release(action)
	check(uninterrupted and (player.position.x - destination) * direction >= 0,
		"escadaria do arco mantém caminhada contínua no sentido %s" % action)

func check_bridge_framing() -> void:
	var previous_size := get_window().size
	get_window().size = Vector2i(390, 844)
	var camera := world.get_node("CameraRig") as Camera3D
	var viewport := get_viewport().get_visible_rect()
	player.reset_moves()
	player.position = Vector3(7.4, .18, 0)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await frames(42)
	check(viewport.has_point(camera.unproject_position(Vector3(11, .95, 0))),
		"câmera em retrato mostra a chegada da ponte antes do salto")
	get_window().size = previous_size

func check_gate_clearance() -> void:
	player.reset_moves()
	player.position = Vector3(15.8, .92, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	await check_gate_walk(&"right", 20.7, 1.0)
	await frames(15)
	await check_gate_walk(&"left", 15.9, -1.0)
	player.position = Vector3(23.55, 1.14, 0)
	player.velocity = Vector3.ZERO
	await frames(12)
	var grounded := player.is_on_floor()
	var start_y := player.position.y
	var apex := start_y
	var hit_ceiling := false
	Input.action_press("jump")
	for frame in 28:
		await frames(1)
		hit_ceiling = hit_ceiling or player.is_on_ceiling()
		apex = maxf(apex, player.position.y)
	Input.action_release("jump")
	check(grounded and not hit_ceiling and apex - start_y > 1.4,
		"salto normal passa sob a primeira ilha da rota elevada")
func check_stance() -> void:
	var collision := player.get_node("Collision") as CollisionShape3D
	var capsule := collision.shape as CapsuleShape3D
	var standing_height := capsule.height
	Input.action_press("crouch")
	await frames(3)
	check(capsule.height < standing_height and is_equal_approx(collision.position.y, capsule.height * .5), "agachamento mantém os pés no chão")

	var roof := StaticBody3D.new()
	var roof_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, .2, 1.5)
	roof_collision.shape = box
	roof.add_child(roof_collision)
	add_child(roof)
	roof.global_position = player.global_position + Vector3.UP * 1.23
	await frames(3)
	Input.action_release("crouch")
	await frames(3)
	check(capsule.height < standing_height, "teto bloqueia retorno à postura em pé")
	roof.queue_free()
	await frames(4)
	check(is_equal_approx(capsule.height, standing_height), "retorno à postura em pé após liberar espaço")

func dust_is_visible() -> bool:
	return player.get_children().any(func(child: Node) -> bool:
		return child.get_script() == DustScript and child.visible)

func check_slide() -> void:
	var dust_nodes: Array[Node] = player.get_children().filter(func(child: Node) -> bool:
		return child.get_script() == DustScript)
	player.global_position = Vector3(1.0, .8, 0)
	player.velocity = Vector3.ZERO
	await frames(20)
	check(player.is_on_floor() and dust_is_visible(), "pouso solta poeira")
	Input.action_press("right")
	await frames(24)
	Input.action_press("crouch")
	await frames(2)
	Input.action_release("crouch")
	Input.action_release("right")
	check(player.get("sliding") and player.velocity.x > player.run_speed, "deslizada conserva impulso após soltar")
	check(not player.is_striking(), "deslizada não conta como ataque")
	check(dust_is_visible(), "derrapagem solta poeira")
	check(not dust_nodes.is_empty() and dust_nodes == player.get_children().filter(func(child: Node) -> bool:
		return child.get_script() == DustScript), "pouso e deslizada reaproveitam os mesmos emissores")
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.15, 2, 1.5)
	wall_collision.shape = box
	wall.add_child(wall_collision)
	add_child(wall)
	wall.global_position = player.global_position + Vector3(.65, .6, 0)
	var impacts: Array[bool] = []
	player.connect("impact", func() -> void: impacts.append(true), CONNECT_ONE_SHOT)
	await frames(8)
	check(not player.get("sliding") and impacts.size() == 1, "parede encerra deslizada e registra impacto")
	wall.queue_free()

func check_touch_roll_impact() -> void:
	player.reset_moves()
	player.position = Vector3(-3, .12, 0)
	player.velocity = Vector3.ZERO
	await frames(20)
	var crate := preload("res://worlds/world_01/level_01/expansion/SurpriseCrate.tscn").instantiate()
	world.add_child(crate)
	crate.global_position = player.global_position + Vector3.RIGHT * 1.15
	player.facing = 1
	var pennant := preload("res://environment/BreakablePennant.tscn").instantiate() as Node3D
	pennant.position = player.position + Vector3(2.6, 1.5, -1.0)
	world.add_child(pennant)
	await frames(2)
	check(is_instance_valid(pennant) and pennant.is_physics_processing(), "faixa permanece montada antes do impacto")
	var pad = world.get_node("CanvasLayer").pad
	pad.show()
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = pad.global_position + pad.roll_center
	touch.pressed = true
	get_viewport().push_input(touch, true)
	await frames(2)
	check(player.is_rolling() and player.roll_streaks.emitting, "toque inicia rolo com efeitos")
	check(player.roll_burst.ring.visible and player.roll_burst.chips.emitting, "rolo abre um anel e lança fragmentos ao ativar")
	touch.pressed = false
	get_viewport().push_input(touch, true)
	await frames(36)
	check(not is_instance_valid(crate) and player.is_rolling(), "rolo quebra e atravessa a caixa com estrela")
	check(not player.roll_burst.ring.visible, "anel de ativação some antes do fim do rolo")
	await frames(18)
	check(not is_instance_valid(pennant), "rolo derruba a faixa ao passar pela rota")
	player.reset_moves()
	check(not player.roll_streaks.emitting, "efeito para quando o rolo acaba")

func check_audio() -> void:
	var music := Audio.music.stream as AudioStreamWAV
	check(Audio.voices.size() == 8 and Audio.music.bus == &"Música" and Audio.music.playing, "oito vozes de efeitos e música dedicada")
	check(music.loop_mode == AudioStreamWAV.LOOP_DISABLED and absf(music.get_length() - 3.4783) < .001
		and Audio.looping_track.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and absf(Audio.looping_track.get_length() - 41.7391) < .001, "intro única seguida por uma faixa em loop")
	Audio.play(&"jump")
	Audio.play(&"coin")
	Audio.play(&"ui")
	var jump_voice := Audio.voices[0]
	var coin_voice := Audio.voices[1]
	var ui_voice := Audio.voices[2]
	check(jump_voice.playing and coin_voice.playing and ui_voice.playing
		and jump_voice.stream != coin_voice.stream and jump_voice.bus == &"SFX Seco" and coin_voice.bus == &"SFX Seco" and ui_voice.bus == &"UI",
		"pulo, moeda, UI e música podem tocar juntos")
	check(jump_voice.pitch_scale >= .94 and jump_voice.pitch_scale <= 1.06, "pitch dos efeitos varia dentro do intervalo")
	for effect in [&"double_jump", &"triple_jump", &"wall_kick", &"boss_hit", &"boss_defeat", &"checkpoint", &"crate"]:
		Audio.play(effect)
	var impact_voices := 0
	for voice in Audio.voices:
		if voice.playing and voice.stream in [Audio.EFFECTS[&"boss_hit"], Audio.EFFECTS[&"boss_defeat"], Audio.EFFECTS[&"crate"]]:
			impact_voices += 1
	check(Audio.voices.size() == 8 and impact_voices == 3 and ui_voice.playing and ui_voice.bus == &"UI",
		"pool preserva o limite de oito vozes e prioriza impactos e interface")
	Audio.play(&"step_wood")
	check(Audio.voices.size() == 8 and not Audio.voices.any(func(voice: AudioStreamPlayer) -> bool:
		return voice.stream == Audio.EFFECTS[&"step_wood"] and voice.playing),
		"passos aguardam uma voz livre quando o pool está cheio")
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectCompressor
		and AudioServer.get_bus_effect(0, 1) is AudioEffectHardLimiter and Audio.duck_peak > 0.0,
		"Master aplica compressor e limiter e impactos solicitam ducking")
	check(Audio.wind.playing and Audio.water.playing and is_equal_approx(Audio.layer_stream.get_length(), Audio.looping_track.get_length()),
		"ambientes estão ativos e a camada tem o mesmo período do loop musical")

func measure_stomp(enemy: Area3D, hold_jump: bool) -> float:
	var impact_samples: Array = []
	var record := func() -> void:
		if Game.is_hit_stopped():
			impact_samples.append([Game.impact_timer.time_left, player.position])
	player.connect("impact", record)
	if hold_jump:
		Input.action_press("jump")
		await frames(2)
	player.position = enemy.position + Vector3(0, 1.30, 0)
	player.velocity = Vector3(0, -5, 0)
	player.set("buffered", 0.0)
	for frame in 16:
		await frames(1)
		if impact_samples.is_empty():
			continue
		player.disconnect("impact", record)
		var launch := player.velocity.y
		while Game.is_hit_stopped():
			await frames(1)
		var duration: float = impact_samples[0][0]
		var impact_position: Vector3 = impact_samples[0][1]
		check(player.position.is_equal_approx(impact_position) and absf(duration - .050) < .001,
			"stomp congela o jogador durante o impacto de 50 ms")
		var peak := player.position.y
		for sample in 32:
			await frames(1)
			if sample == 11:
				check(is_instance_valid(enemy) and enemy.get_node("Visual").position.y > .25, "derrota eleva o modelo antes do estouro")
			peak = maxf(peak, player.position.y)
		Input.action_release("jump")
		check(launch > 0 and not is_instance_valid(enemy), "o inimigo derrotado libera o quique")
		return peak - impact_position.y
	player.disconnect("impact", record)
	Input.action_release("jump")
	check(false, "o salto deve atingir o inimigo por cima")
	return 0.0

func check_touch_movement(pad: Control) -> void:
	var unit: float = pad.get("unit")
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.pressed = true
	touch.position = pad.global_position + Vector2(pad.get("stick_center"))
	get_viewport().push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.index = touch.index
	for side in [1.0, -1.0, 1.0, -1.0]:
		drag.position = touch.position + Vector2.RIGHT * side * 66 * unit
		get_viewport().push_input(drag, true)
		check(Input.get_axis("left", "right") * side > .9 and not Input.is_action_pressed("roll"),
			"inverter o direcional move o jogador sem disparar Rolo")
		await frames(1)
	touch.pressed = false
	get_viewport().push_input(touch, true)

	touch.position = pad.global_position + pad.size * Vector2(.5, .75)
	touch.pressed = true
	get_viewport().push_input(touch, true)
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
		drag.position = touch.position + direction * 66 * unit
		get_viewport().push_input(drag, true)
		check(not Input.is_action_pressed("roll") and not Input.is_action_pressed("jump"),
			"arrastar na área livre não dispara Rolo ou Pulo")
	touch.pressed = false
	get_viewport().push_input(touch, true)
	await frames(2)
	check(not player.is_rolling(), "nenhum toque inicia o Rolo")

	touch.position = pad.global_position + Vector2(pad.get("roll_center"))
	touch.pressed = true
	get_viewport().push_input(touch, true)
	check(Input.is_action_pressed("roll") and not Input.is_action_pressed("jump"), "ícone de rotação captura o próprio toque")
	touch.pressed = false
	get_viewport().push_input(touch, true)
	check(not Input.is_action_pressed("roll"), "soltar ícone libera ação de rolo")

func check_camera_jump() -> void:
	var camera := world.get_node("CameraRig") as Camera3D
	await frames(65)
	var ground_y := player.position.y
	var camera_y := camera.position.y
	var visual: Node3D = player.visual
	var clips := 0
	for action in [&"Jump", &"Fall", &"Land", &"Hurt", &"Roll"]:
		var clip := visual.library.get_animation(StringName("actions/" + str(action))) as Animation
		if clip and clip.track_get_key_count(0) >= 4:
			clips += 1
	check(clips == 5, "decolagem, queda, pouso, dano e rolo têm clipes com pelo menos quatro chaves")
	var jump_played := false
	var fall_played := false
	var land_played := false
	var rise := 0.0
	var camera_motion := 0.0
	Input.action_press("jump")
	for frame in 46:
		await frames(1)
		jump_played = jump_played or (visual.authored_pose and visual.playback.get_current_node() == &"Jump")
		fall_played = fall_played or (visual.authored_pose and visual.playback.get_current_node() == &"Fall")
		land_played = land_played or (visual.authored_pose and visual.playback.get_current_node() == &"Land")
		rise = maxf(rise, player.position.y - ground_y)
		camera_motion = maxf(camera_motion, absf(camera.position.y - camera_y))
	Input.action_release("jump")
	check(player.is_on_floor() and rise > 1.2 and camera_motion < .035,
		"câmera mantém a altura durante um salto completo em solo plano")
	check(jump_played and fall_played and land_played, "salto completo toca os clipes de subida, queda e pouso")
	world.set_quality(0)
	check(player.quality == 0 and camera.quality == 0 and visual.quality == 0, "perfil Baixo chega ao jogador, rig e câmera")
	world.set_quality(2)
	player.impact.emit()
	camera._process(.025)
	check(camera.h_offset == 0.0 and absf(camera.v_offset) > .01, "impacto gera tremor vertical no perfil Alto")
	var normal_shake := absf(camera.v_offset)
	var saved_shake: bool = camera.reduced_shake
	camera.reduced_shake = true
	player.impact.emit()
	camera._process(.025)
	check(is_equal_approx(absf(camera.v_offset), normal_shake * camera.reduced_shake_multiplier),
		"preferência de tremor reduzido atenua o impacto")
	camera.reduced_shake = saved_shake

	world.set_quality(int(Save.data.get_value("video", "perfil", 1)))

func check_camera_tilt() -> void:
	var camera := world.get_node("CameraRig") as Camera3D
	player.reset_moves()
	player.position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await frames(65)
	var rest_pitch := deg_to_rad(camera.rest_pitch_degrees)
	Input.action_press("crouch")
	await frames(15)
	check(camera.rotation.x < rest_pitch - .01, "câmera olha para baixo ao agachar")
	Input.action_release("crouch")
	await frames(65)
	check(absf(camera.rotation.x - rest_pitch) < .003, "câmera retorna suavemente ao levantar")
	player.set_physics_process(false)
	player.global_position.y += 4.0
	player.velocity = Vector3.ZERO
	player.move_and_slide()
	player.velocity.y = -15.0
	camera._process(.15)
	check(camera.rotation.x < rest_pitch - .01, "câmera olha para baixo em queda rápida")
	camera.lock_arena(player.global_position)
	camera._process(.025)
	check(is_equal_approx(camera.rotation.x, rest_pitch), "arena mantém a inclinação padrão")
	camera.release_arena()

func _ready() -> void:
	Calm.enemies(get_tree(), Vector2.ZERO)
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	check_audio()
	await frames(20)
	check(player.is_on_floor(),"spawn e chão")
	await check_stance()
	await check_camera_jump()
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/sky-start.png")
	var hud := world.get_node("CanvasLayer")
	var pad := hud.get("pad") as Control
	pad.hide()
	var touch_targets: Array[Vector2] = [pad.get("stick_center") + Vector2.RIGHT * 66 * float(pad.get("unit")), pad.get("jump_center"), pad.get("roll_center")]
	for index in touch_targets.size():
		var down := InputEventScreenTouch.new()
		down.index=index
		down.pressed=true
		down.position=pad.global_position+touch_targets[index]
		get_viewport().push_input(down,true)
	await frames(2)
	check(pad.visible and Input.is_action_pressed("right") and Input.is_action_pressed("jump") and Input.is_action_pressed("roll"), "primeiro toque revela os controles e permite multitouch")
	for index in touch_targets.size():
		var up := InputEventScreenTouch.new()
		up.index=index
		up.pressed=false
		get_viewport().push_input(up,true)
	await check_touch_movement(pad)
	player.position = Vector3(-3, .12, 0)
	player.velocity = Vector3.ZERO
	await frames(10)
	check(player.is_rolling(), "rolo pedido um pouco antes do pouso começa ao tocar o chão")
	player.reset_moves()
	player.velocity = Vector3.ZERO
	player.position = Vector3(-3, .02, 0)
	await frames(2)
	check(not Input.is_action_pressed("jump") and not Input.is_action_pressed("right"),"liberação dos dedos")
	var toggle := InputEventAction.new()
	toggle.action = &"touch_toggle"
	toggle.pressed = true
	get_viewport().push_input(toggle)
	hud.layout()
	check(not pad.visible, "atalho mantém os controles ocultos após recalcular o layout")
	get_viewport().push_input(toggle)
	check(pad.visible, "atalho volta a exibir os controles")
	Input.action_press("right")
	await frames(33)
	check(is_equal_approx(player.velocity.x, player.run_speed),"aceleração até corrida")
	Input.action_press("jump")
	await frames(7)
	check(player.position.y>.4,"salto")
	Input.action_release("jump")
	await frames(2)
	Input.action_press("jump")
	await frames(3)
	check(player.get_node("State").get("current")==&"DoubleJump","salto duplo")
	Input.action_release("jump")
	Input.action_press("roll")
	await frames(3)
	check(not player.is_rolling(), "rolo bloqueado no ar")
	Input.action_release("roll")
	Input.action_release("right")
	player.position=Vector3(4.1,.18,0)
	player.velocity=Vector3.ZERO
	await frames(20)
	Save.write("teste", "checkpoint", true)
	Input.action_press("right")
	await frames(107)
	Input.action_release("right")
	check(player.position.x>10 and player.position.y>0,"travessia da ponte curva")
	await frames(22)
	check(Game.counts[0]>0,"Area3D de coleta")
	var beacon := world.get_node("Gameplay/Checkpoints/Beacon") as Area3D
	check(beacon.get("activated") and Game.checkpoint.is_equal_approx(Vector3(10.6, .8, 0))
		and hud.notice.is_visible_in_tree(), "primeiro checkpoint mantém respawn e exibe o aviso")
	check(beacon.get_node("Flame").scale.is_equal_approx(beacon.get("activated_flame_scale")),
		"chama chega à escala final do checkpoint")
	await frames(35)
	var checkpoint_save := ConfigFile.new()
	check(checkpoint_save.load(Save.PATH) == OK and checkpoint_save.get_value("teste", "checkpoint", false),
		"checkpoint grava progresso pendente em segundo plano")
	player.position.y=-9
	await frames(32)
	check(absf(player.position.x-Game.checkpoint.x)<.2 and Game.health==3,"respawn no checkpoint")
	await frames(85)
	var enemy := world.get_node("Gameplay/Enemies/Sporeling") as Area3D
	player.position = enemy.position + Vector3(.37,.01,0)
	await frames(4)
	check(Game.health==3,"antecipação do dano lateral")
	await frames(9)
	check(Game.health==2,"dano lateral")
	await frames(4)
	check(Game.health==2,"invulnerabilidade")
	var enemy_position := enemy.position
	var normal_height := await measure_stomp(enemy, false)
	var second_enemy := preload("res://enemies/mushroom/Mushroom.tscn").instantiate() as Area3D
	second_enemy.position = enemy_position
	world.get_node("Gameplay/Enemies").add_child(second_enemy)
	var held_height := await measure_stomp(second_enemy, true)
	check(Game.counts[1] >= 2 and held_height > normal_height + 0.55, "segurar pulo no stomp aumenta a altura do quique")
	var coins_after_stomp: int = Game.counts[1]
	Input.action_press("right")
	await frames(63)
	Input.action_release("right")
	check(Game.counts[1] >= coins_after_stomp + 3,
		"sequência de moedas recebe a descida após o pisão")
	hud.toggle_pause()
	check(get_tree().paused,"menu pausa")
	var paused_time := Game.run_time
	await frames(8)
	check(paused_time > 0.0 and Game.run_time == paused_time, "relógio da partida para no menu")
	var stick_x: float = pad.get("stick_center").x
	var roll_x: float = pad.get("roll_center").x
	hud.pause_menu.change_side()
	check(is_equal_approx(roll_x + pad.get("roll_center").x, pad.size.x), "modo canhoto espelha o botão de Rolo")
	hud.pause_menu.change_size()
	hud.pause_menu.change_opacity()
	check((stick_x < pad.size.x / 2) != (pad.get("stick_center").x < pad.size.x / 2), "modo canhoto espelha o direcional")
	for expected in [[true, false], [true, true], [false, false]]:
		hud.pause_menu.cycle_sound()
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Audio.MUSIC_BUS)) == expected[0]
			and AudioServer.is_bus_mute(0) == expected[1], hud.pause_menu.sound_button.text + " silencia só o que promete")
	hud.pause_menu.toggle_camera_shake()
	var camera := world.get_node("CameraRig")
	check(camera.reduced_shake and "Reduzido" in hud.pause_menu.shake_button.text, "opção reduz tremor da câmera")
	var saved := ConfigFile.new()
	Save.flush()
	saved.load(Save.PATH)
	check(saved.get_value("toque", "canhoto") == pad.get("left_handed")
		and saved.get_value("toque", "tamanho") == hud.pause_menu.size_index
		and saved.get_value("toque", "opacidade") == hud.pause_menu.opacity_index, "preferências de toque gravadas")
	check(saved.get_value("video", "tremor_reduzido"), "opção de tremor é persistida")
	hud.toggle_pause()
	await frames(4)
	check(Game.run_time > paused_time, "relógio volta a contar após fechar o menu")
	hud.pause_menu.cycle_profile()
	check(world.quality==int(Save.data.get_value("video","perfil",-1)),"perfil persistido")
	player.position=Vector3(19.7,2,0)
	await frames(25)
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/sky-gate.png")
	player.position=Vector3(20.1,3.05,0)
	await frames(5)
	check(not Game.complete and Game.counts[2]==1 and not get_tree().paused,"cristal azul sem concluir a fase")
	get_tree().paused = false
	await check_slide()
	await check_touch_roll_impact()
	Engine.time_scale = .8
	Game.hit_stop(.05)
	await frames(2)
	Game.hit_stop(.05)
	Game.hit_stop(.01)
	get_tree().paused = true
	await get_tree().create_timer(.025, true, false, true).timeout
	check(Game.is_hit_stopped(), "impacto sobreposto prolonga a pausa e ignora pedidos mais curtos")
	await get_tree().create_timer(.07, true, false, true).timeout
	check(not Game.is_hit_stopped() and is_equal_approx(Engine.time_scale, .8),
		"pausa do menu não impede que o impacto restaure a velocidade anterior")
	Engine.time_scale = 1.0
	get_tree().paused = false
	var completed_time := Game.run_time
	Game.finish_level()
	var victory_playing := false
	for voice in Audio.voices:
		victory_playing = victory_playing or (voice.stream == Audio.EFFECTS[&"victory"] and voice.playing)
	check(victory_playing and not Audio.music.playing and not Audio.spare_music.playing,
		"vitória para a música e toca o jingle com o jogo pausado")
	await frames(4)
	check(Game.run_time == completed_time, "relógio congela na conclusão")
	var results := ConfigFile.new()
	Save.flush()
	check(results.load(Save.PATH) == OK, "resultado gravado em disco")
	var best_time := float(results.get_value("Jardins", "melhor_tempo", INF))
	check(best_time > 0.0 and (best_time < completed_time or is_equal_approx(best_time, completed_time)),
		"a conclusão grava o melhor tempo")
	if OS.is_debug_build():
		var lines := FileAccess.get_file_as_string(Game.RUN_LOG_PATH).strip_edges().split("\n")
		var entry: Variant = JSON.parse_string(lines[-1])
		check(entry is Dictionary and not str(entry.get("data", "")).is_empty()
			and is_equal_approx(float(entry.get("total", -1)), completed_time)
			and entry.get("splits", {}).has("Beacon")
			and is_equal_approx(float(entry.get("splits", {}).get("Conclusão", -1)), completed_time),
			"log de debug registra data, total e parciais por checkpoint")

	Game.begin()
	check(Game.run_time == 0.0 and Game.splits.is_empty(), "nova partida zera tempo e parciais")
	Game.run_time = best_time + 5.0
	Game.finish_level()
	Save.flush()
	check(results.load(Save.PATH) == OK and results.get_value("Jardins", "melhor_tempo", -1) == best_time,
		"corrida mais lenta conserva o melhor tempo em disco")
	Game.begin()
	Game.run_time = best_time * .5
	Game.finish_level()
	Save.flush()
	check(results.load(Save.PATH) == OK and results.get_value("Jardins", "melhor_tempo", -1) < best_time,
		"corrida mais rápida substitui o melhor tempo em disco")
	check(hud.pause_menu.island_map.is_visible_in_tree() and Game.level.title in hud.pause_menu.island_map.island_buttons[0].text
		and "ILHA ATUAL" in hud.pause_menu.island_map.island_buttons[0].text and not hud.pause_menu.island_map.island_buttons[1].disabled,
		"mapa mostra a ilha atual e desbloqueia a próxima")
	get_tree().paused = false
	Game.begin()
	var gate := preload("res://collectibles/FinishBeacon.tscn").instantiate() as Area3D
	gate.position = Vector3(-3, .72, 0)
	world.add_child(gate)
	player.position = gate.position + Vector3.UP * 2.26
	player.velocity = Vector3.ZERO
	await frames(4)
	check(Game.complete and Game.goal_bonus == 9 and Game.counts[1] == 9,
		"atravessar a meta pelo topo paga o bônus máximo uma vez")
	Game.collect(2, true, 9)
	check(Game.counts[1] == 9, "meta concluída bloqueia pagamento duplicado")
	for voice in Audio.voices:
		voice.stop()
	Audio.reset_pickup_chains()
	Audio.play(&"coin")
	Audio.play(&"coin")
	var pitches: Array[float] = []
	for voice in Audio.voices:
		if voice.stream in Audio.effect_streams[&"coin"] and voice.playing:
			pitches.append(voice.pitch_scale)
	pitches.sort()
	check(pitches.size() == 2 and is_equal_approx(pitches[0], 1.0) and is_equal_approx(pitches[1], pow(2.0, 2.0 / 12.0)),
		"moedas próximas sobem de tom no pool de vozes")
	get_tree().paused = false
	await check_gate_clearance()
	await check_bridge_framing()
	await check_camera_tilt()
	Audio.stop_all()
	await get_tree().create_timer(.3,true,false,true).timeout
	get_tree().quit(failed)
