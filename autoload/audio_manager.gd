extends Node

const RollSound = preload("res://audio/sfx/roll.wav")
const MUSIC_BUS := &"Música"
const SFX_BUS := &"SFX"
const DRY_SFX_BUS := &"SFX Seco"
const SFX_DIRECTORY := "res://audio/sfx/"
const PICKUP_STEPS := [0, 2, 4, 7, 9, 12]
const PICKUP_CHAIN_WINDOW_MS := 650
const JUMP_GAIN_DB := -8.0
const REVERB_EFFECTS := [&"double_jump", &"triple_jump", &"wall_kick", &"crystal_shell"]
const UI_BUS := &"UI"
const IMPACT_DUCK_DB := {
	&"land": 2.5, &"crate": 3.0, &"stomp": 5.0, &"pound": 8.0,
	&"hurt": 6.0, &"boss_hit": 7.0, &"boss_defeat": 9.0,
}
const EFFECTS := {
	&"step_grass": preload("res://audio/sfx/step_grass.wav"),
	&"step_stone": preload("res://audio/sfx/step_stone.wav"),
	&"step_wood": preload("res://audio/sfx/step_wood.wav"),
	&"jump": preload("res://audio/sfx/jump.wav"),
	&"land": preload("res://audio/sfx/land.wav"),
	&"pound": preload("res://audio/sfx/pound.wav"),
	&"wind_feather": preload("res://audio/sfx/wind_feather.wav"),
	&"crystal_shell": preload("res://audio/sfx/crystal_shell.wav"),
	&"barrel_graze": preload("res://audio/sfx/barrel_graze.wav"),
	&"carrot": preload("res://audio/sfx/carrot.wav"),
	&"ear_glide": preload("res://audio/sfx/ear_glide.wav"),
	&"golden_jump": preload("res://audio/sfx/golden_jump.wav"),
	&"coin": preload("res://audio/sfx/coin.wav"),
	&"stomp": preload("res://audio/sfx/stomp.wav"),
	&"hurt": preload("res://audio/sfx/hurt.wav"),
	&"crystal": preload("res://audio/sfx/crystal.wav"),
	&"heal": preload("res://audio/sfx/heal.wav"),
	&"checkpoint": preload("res://audio/sfx/checkpoint.wav"),
	&"crate": preload("res://audio/sfx/crate.wav"),
	&"double_jump": preload("res://audio/sfx/double_jump.wav"),
	&"triple_jump": preload("res://audio/sfx/triple_jump.wav"),
	&"wall_kick": preload("res://audio/sfx/wall_kick.wav"),
	&"boss_warning": preload("res://audio/sfx/ui.wav"),
	&"boss_hit": preload("res://audio/sfx/boss_hit.wav"),
	&"boss_defeat": preload("res://audio/sfx/boss_defeat.wav"),
	&"victory": preload("res://audio/sfx/victory.wav"),
	&"ui": preload("res://audio/sfx/ui.wav"),
}
var voices: Array[AudioStreamPlayer] = []
var effect_streams: Dictionary[StringName, Array] = {}
var last_variant: Dictionary[StringName, int] = {}
var cursor := 0
var pickup_chains: Dictionary[StringName, int] = {}
var last_pickup_msec: Dictionary[StringName, int] = {}
var voice_priorities: PackedInt32Array
var music_bus := -1
var music_bus_db := 0.0
var duck_db := 0.0
var duck_peak := 0.0
var duck_until_msec := 0
var last_mix_msec := 0
var layer_base: AudioStreamWAV
var layer_stream: AudioStreamWAV
var intensity := 0.0
var target_intensity := 0.0
@onready var layer := $Intensity as AudioStreamPlayer
@onready var wind := $Wind as AudioStreamPlayer
@onready var water := $Water as AudioStreamPlayer
@onready var music := $StageMusic as AudioStreamPlayer
@onready var spare_music := $StageMusicAlt as AudioStreamPlayer
var music_fade: Tween
var prepared_loops: Dictionary[AudioStreamWAV, AudioStreamWAV] = {}
var current_track: AudioStreamWAV
var looping_track: AudioStreamWAV
var supports_haptics := false

func _ready() -> void:
	_load_effect_streams()
	voices.assign($Effects.get_children())
	voice_priorities.resize(voices.size())
	music_bus = AudioServer.get_bus_index(MUSIC_BUS)
	music_bus_db = AudioServer.get_bus_volume_db(music_bus)
	last_mix_msec = Time.get_ticks_msec()
	music.finished.connect(_play_music_loop.bind(music))
	spare_music.finished.connect(_play_music_loop.bind(spare_music))
	supports_haptics = OS.has_feature("mobile")
	if OS.has_feature("web"):
		music.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		spare_music.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		for player in [layer, wind, water]:
			player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		for voice in voices:
			voice.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
		for streams in effect_streams.values():
			for stream: AudioStream in streams:
				_register_sample(stream)
		supports_haptics = JavaScriptBridge.eval("typeof navigator.vibrate === 'function'") == true
	else:
		var warmup := AudioStreamPlayer.new()
		warmup.bus = DRY_SFX_BUS
		warmup.volume_linear = 0.0
		warmup.stream = EFFECTS[&"checkpoint"]
		add_child(warmup)
		warmup.finished.connect(warmup.queue_free)
		warmup.play()

func _load_effect_streams() -> void:
	var files := ResourceLoader.list_directory(SFX_DIRECTORY)
	files.sort()
	for effect: StringName in EFFECTS:
		var streams: Array[AudioStream] = []
		var prefix := String(effect) + "_"
		for filename in files:
			if not filename.begins_with(prefix) or not filename.ends_with(".wav"):
				continue
			var suffix := filename.get_basename().trim_prefix(prefix)
			if not suffix.is_valid_int() or suffix.to_int() < 1 or suffix != str(suffix.to_int()):
				continue
			var stream := load(SFX_DIRECTORY + filename) as AudioStream
			if stream:
				streams.append(stream)
		if streams.is_empty():
			streams.append(EFFECTS[effect])
		effect_streams[effect] = streams

func _choose_effect_stream(effect: StringName) -> AudioStream:
	var streams: Array = effect_streams[effect]
	if streams.size() == 1:
		return streams[0]
	var previous := int(last_variant.get(effect, -1))
	var index := randi_range(0, streams.size() - (1 if previous < 0 else 2))
	if previous >= 0 and index >= previous:
		index += 1
	last_variant[effect] = index
	return streams[index]

func _register_sample(stream: AudioStream) -> void:
	if OS.has_feature("web") and stream and not AudioServer.is_stream_registered_as_sample(stream):
		AudioServer.register_stream_as_sample(stream)

func setup_roll(player: AudioStreamPlayer) -> void:
	player.stream = prepare_music_loop(RollSound)
	if OS.has_feature("web"):
		player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE

func reset_pickup_chains() -> void:
	pickup_chains.clear()
	last_pickup_msec.clear()

func play(effect: StringName, volume_db := 0.0) -> void:
	if not effect_streams.has(effect):
		return
	var impact_db := float(IMPACT_DUCK_DB.get(effect, 0.0))
	if impact_db > 0.0:
		duck_peak = maxf(duck_peak, impact_db)
		duck_until_msec = Time.get_ticks_msec() + 145
	var priority := 2 if impact_db > 0.0 or effect == &"ui" else 1
	if effect == &"victory":
		priority = 3
	var index := _next_voice(0 if String(effect).begins_with("step_") else priority)
	if index < 0:
		return
	var voice := voices[index]
	voice.stop()
	voice.bus = UI_BUS if effect == &"ui" else (
		SFX_BUS if effect in REVERB_EFFECTS else DRY_SFX_BUS)
	if effect in [&"coin", &"crystal"]:
		var now := Time.get_ticks_msec()
		var step := 0
		if last_pickup_msec.has(effect) and now - last_pickup_msec[effect] <= PICKUP_CHAIN_WINDOW_MS:
			step = mini(pickup_chains[effect] + 1, PICKUP_STEPS.size() - 1)
		last_pickup_msec[effect] = now
		pickup_chains[effect] = step
		voice.pitch_scale = pow(2.0, PICKUP_STEPS[step] / 12.0)
	else:
		voice.pitch_scale = 1.0 if effect == &"victory" else randf_range(0.94, 1.06)
	voice.volume_db = volume_db + (JUMP_GAIN_DB if effect == &"jump" else 0.0)
	voice.stream = _choose_effect_stream(effect)
	voice.play()

func _next_voice(priority: int) -> int:
	var replace := -1
	for offset in voices.size():
		var index := (cursor + offset) % voices.size()
		if not voices[index].playing:
			replace = index
			break
		if voice_priorities[index] < priority and (replace < 0 or voice_priorities[index] < voice_priorities[replace]):
			replace = index
	if replace >= 0:
		voice_priorities[replace] = priority
		cursor = (replace + 1) % voices.size()
	return replace

func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	var elapsed := minf(float(now - last_mix_msec) * .001, .1)
	last_mix_msec = now
	if now >= duck_until_msec:
		duck_peak = 0.0
	var next_duck := move_toward(duck_db, duck_peak, elapsed * (430.0 if duck_peak > duck_db else 23.0))
	if next_duck != duck_db:
		duck_db = next_duck
		AudioServer.set_bus_volume_db(music_bus, music_bus_db - duck_db)
	if layer.playing and current_track == layer_base:
		intensity = move_toward(intensity, target_intensity, elapsed * .7)
		layer.volume_linear = intensity * .65

func configure_stage_audio(base: AudioStreamWAV, overlay: AudioStreamWAV, wind_loop: AudioStreamWAV, water_loop: AudioStreamWAV) -> void:
	layer_base = base
	layer_stream = prepare_music_loop(overlay) if overlay else null
	target_intensity = 0.0
	_play_ambience(wind, wind_loop, -15.0)
	_play_ambience(water, water_loop, -60.0)

func _play_ambience(player: AudioStreamPlayer, stream: AudioStreamWAV, gain: float) -> void:
	_clear_player(player)
	if stream:
		player.stream = prepare_music_loop(stream)
		player.volume_db = gain
		player.play()

func set_water_proximity(amount: float) -> void:
	water.volume_linear = amount * .42

func set_music_intensity(value: float) -> void:
	target_intensity = clampf(value, 0.0, 1.0)

func _start_layer() -> void:
	if current_track == layer_base and layer_stream:
		layer.stream = layer_stream
		intensity = 0.0
		layer.volume_linear = 0.0
		layer.play()

func clear_stage_audio() -> void:
	_clear_player(layer)
	_clear_player(wind)
	_clear_player(water)
	layer_base = null
	layer_stream = null
	target_intensity = 0.0

func prepare_music_loop(loop: AudioStreamWAV) -> AudioStreamWAV:
	if not prepared_loops.has(loop):
		var track := loop.duplicate() as AudioStreamWAV
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_begin = 0
		track.loop_end = roundi(loop.get_length() * loop.mix_rate)
		_register_sample(track)
		prepared_loops[loop] = track
	return prepared_loops[loop]

func play_stage_music(intro: AudioStreamWAV, loop: AudioStreamWAV, fade := 0.0) -> void:
	if not loop or (music.playing and current_track == loop):
		return
	_clear_music_fade()
	var fade_layer := layer.playing and fade > 0.0 and loop != layer_base
	if not fade_layer:
		_clear_player(layer)
	var outgoing := music
	music = spare_music
	spare_music = outgoing
	current_track = loop
	looping_track = prepare_music_loop(loop)
	music.stream = intro if intro else looping_track
	_register_sample(intro)
	music.volume_db = -60.0 if fade > 0.0 else 0.0
	music.play()
	if not intro:
		_start_layer()
	if fade > 0.0:
		music_fade = create_tween().set_ignore_time_scale().set_parallel()
		music_fade.tween_property(music, "volume_db", 0.0, fade)
		music_fade.tween_property(outgoing, "volume_db", -60.0, fade)
		if fade_layer:
			music_fade.tween_property(layer, "volume_linear", 0.0, fade)
		music_fade.chain().tween_callback(_clear_player.bind(outgoing))
		if fade_layer:
			music_fade.parallel().tween_callback(_clear_player.bind(layer))
	else:
		_clear_player(outgoing)

func _play_music_loop(player: AudioStreamPlayer) -> void:
	if player == music and looping_track and music.stream != looping_track:
		music.stream = looping_track
		music.play()
		_start_layer()

func _clear_player(player: AudioStreamPlayer) -> void:
	player.stop()
	player.stream = null

func _clear_music_fade() -> void:
	if music_fade:
		music_fade.kill()
		music_fade = null
	_clear_player(spare_music)

func stop_music(fade := 0.0) -> void:
	_clear_music_fade()
	_clear_player(layer)
	current_track = null
	looping_track = null
	if fade > 0.0 and music.playing:
		music_fade = create_tween().set_ignore_time_scale()
		music_fade.tween_property(music, "volume_db", -60.0, fade)
		music_fade.tween_callback(_clear_player.bind(music))
	else:
		_clear_player(music)

func stop_all() -> void:
	for voice in voices:
		_clear_player(voice)
	stop_music()
	clear_stage_audio()
	duck_peak = 0.0
	duck_until_msec = 0

func vibrate(duration_ms: int) -> void:
	if supports_haptics:
		Input.vibrate_handheld(duration_ms)
