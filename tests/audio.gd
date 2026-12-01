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

	Audio.reset_coin_chain()
	for semitone: int in SEMITONES:
		var voice := play_and_inspect(&"coin")
		check(is_equal_approx(voice.pitch_scale, pow(2.0, semitone / 12.0)),
			"moeda alcança %s semitons" % semitone)
		check(voice.bus == &"SFX" and voice.stream in Audio.effect_streams[&"coin"],
			"moeda usa variação no bus com reverb")
	voice_after_timeout()
	var reverb := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"SFX"), 0) as AudioEffectReverb
	check(reverb != null and is_equal_approx(reverb.wet, .10), "SFX recebe reverb curto a 10%")
	check(play_and_inspect(&"land").bus == &"SFX Seco" and play_and_inspect(&"ui").bus == &"UI",
		"pouso e interface mantêm o caminho seco")

func play_and_inspect(effect: StringName) -> AudioStreamPlayer:
	for voice in Audio.voices:
		voice.stop()
	Audio.play(effect)
	return Audio.voices[posmod(Audio.cursor - 1, Audio.voices.size())]

func voice_after_timeout() -> void:
	Audio.last_coin_msec = Time.get_ticks_msec() - 651
	var voice := play_and_inspect(&"coin")
	check(voice.pitch_scale == 1.0, "cadeia recomeça após 650 ms")

func listen() -> void:
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	add_child(player)
	for effect: StringName in COUNTS:
		for stream: AudioStream in Audio.effect_streams[effect]:
			print(stream.resource_path.get_file())
			player.stream = stream
			player.play()
			await get_tree().create_timer(.55).timeout
	print("Escala da moeda")
	Audio.reset_coin_chain()
	for _step in SEMITONES:
		Audio.play(&"coin")
		await get_tree().create_timer(.28).timeout
