extends Node

const COUNTS := {
	&"jump": 3, &"double_jump": 1, &"triple_jump": 1, &"wall_kick": 1,
	&"coin": 2, &"crystal": 3, &"crystal_shell": 1,
}
const SEMITONES := [0, 2, 4, 7, 9, 12, 12, 12]
var failures := 0

func check(ok: bool, description: String) -> void:
	print(("PASS " if ok else "FAIL ") + description)
	if not ok:
		failures += 1

func _ready() -> void:
	if "--listen" in OS.get_cmdline_user_args():
		await listen()
	else:
		run_checks()
	Audio.stop_all()
	await get_tree().create_timer(.25).timeout
	get_tree().quit(failures)

func run_checks() -> void:
	for effect: StringName in COUNTS:
		var streams: Array = Audio.effect_streams.get(effect, [])
		check(streams.size() >= COUNTS[effect], "%s tem todos os WAVs" % effect)
		var valid_wavs := not streams.is_empty()
		for stream: AudioStreamWAV in streams:
			valid_wavs = valid_wavs and stream.mix_rate == 32000 and not stream.stereo 				and stream.format == AudioStreamWAV.FORMAT_16_BITS and stream.get_length() < .25
		check(valid_wavs, "%s usa PCM mono de 32 kHz e 16 bits" % effect)
		var previous: AudioStream
		var different := true
		for _draw in 16:
			var stream := Audio._choose_effect_stream(effect)
			different = different and (streams.size() == 1 or stream != previous)
			previous = stream
		check(different, "%s evita repetir uma variação consecutiva" % effect)
		if streams.size() == 1:
			check(previous == Audio.EFFECTS[effect], "%s mantém o fallback sem sufixo" % effect)

	for effect: StringName in [&"jump", &"coin", &"crystal"]:
		var fallback: AudioStreamWAV = Audio.EFFECTS[effect]
		var takes: Array = [fallback] + Audio.effect_streams[effect]
		var samples := {}
		for stream: AudioStreamWAV in takes:
			samples[stream.data.hex_encode()] = true
		check(samples.size() == takes.size(), "%s tem PCM distinto em todas as tomadas" % effect)
		check(takes.all(func(stream: AudioStreamWAV) -> bool: return stream.get_length() < .13),
			"%s tem todas as tomadas abaixo de 130 ms" % effect)
		var voice := play_and_inspect(effect)
		check(voice.bus == &"SFX Seco" and voice.stream in Audio.effect_streams[effect],
			"%s usa uma variante no bus seco" % effect)
	check(is_equal_approx(play_and_inspect(&"jump").volume_db, -8.0), "pulo toca a −8 dB")

	Audio.reset_pickup_chains()
	for semitone: int in SEMITONES:
		for effect: StringName in [&"coin", &"crystal"]:
			var voice := play_and_inspect(effect)
			check(is_equal_approx(voice.pitch_scale, pow(2.0, semitone / 12.0)),
				"%s alcança %s semitons na própria cadeia" % [effect, semitone])
	for effect: StringName in [&"coin", &"crystal"]:
		Audio.last_pickup_msec[effect] = Time.get_ticks_msec() - 651
		check(play_and_inspect(effect).pitch_scale == 1.0, "%s recomeça após 650 ms" % effect)
	var reverb := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"SFX"), 0) as AudioEffectReverb
	check(reverb != null and is_equal_approx(reverb.wet, .10), "SFX recebe reverb curto a 10%")
	check(play_and_inspect(&"land").bus == &"SFX Seco" and play_and_inspect(&"ui").bus == &"UI",
		"pouso e interface mantêm o caminho seco")

func play_and_inspect(effect: StringName) -> AudioStreamPlayer:
	for voice in Audio.voices:
		voice.stop()
	Audio.play(effect)
	return Audio.voices[posmod(Audio.cursor - 1, Audio.voices.size())]

func listen() -> void:
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX Seco"
	add_child(player)
	for effect: StringName in [&"jump", &"coin", &"crystal"]:
		player.volume_db = Audio.JUMP_GAIN_DB if effect == &"jump" else 0.0
		for stream: AudioStream in Audio.effect_streams[effect]:
			print(stream.resource_path.get_file())
			player.stream = stream
			player.play()
			await get_tree().create_timer(.55).timeout
	for effect: StringName in [&"coin", &"crystal"]:
		print("Escala de %s" % effect)
		Audio.reset_pickup_chains()
		for _step in SEMITONES:
			Audio.play(effect)
			await get_tree().create_timer(.28).timeout
