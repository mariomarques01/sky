extends Node
signal changed
signal checkpoint_activated
signal collected(kind: int)
signal coin_reward(healed: bool)
signal chain_reward(healed: bool)
const COINS_PER_REWARD := 30
signal finished
signal medal_found(found: int, total: int)
const LevelDefinition = preload("res://worlds/level_definition.gd")
var level := LevelDefinition.new()
var health := 3
var counts := [0,0,0]
var treasure_ids: Array[String] = []

func treasure_count() -> int:
	var found := 0
	for treasure_id in treasure_ids:
		if Save.data.get_value(level.treasure_section, treasure_id, false):
			found += 1
	return found

func treasure_progress() -> String:
	return "%d/%d" % [treasure_count(), treasure_ids.size()]
func treasure_stars() -> int:
	if treasure_ids.is_empty():
		return 0
	return floori(3.0 * treasure_count() / treasure_ids.size())

var checkpoint := Vector3.ZERO
var complete := false
var goal_bonus := 0
var medals: Dictionary[String, bool] = {}
var medal_total := 0
var run_time := 0.0
var split_reference: Dictionary = {}
var checkpoint_delta := NAN
var splits: Dictionary[StringName, float] = {}
const RUN_LOG_PATH := "user://run_log.txt"
const MIN_IMPACT_TIME_SCALE := .001
const TIMER_EPSILON := .000001
var impact_timer: SceneTreeTimer
var previous_time_scale := 1.0

func hit_stop(duration: float) -> void:
	if duration <= 0.0:
		return
	var wait := maxf(duration - TIMER_EPSILON, TIMER_EPSILON)
	if impact_timer:
		impact_timer.time_left = maxf(impact_timer.time_left, wait)
		return
	previous_time_scale = Engine.time_scale
	# A nonzero step keeps the physics solver stable.
	Engine.time_scale = MIN_IMPACT_TIME_SCALE
	impact_timer = get_tree().create_timer(wait, true, false, true)
	impact_timer.timeout.connect(cancel_hit_stop)

func is_hit_stopped() -> bool:
	return impact_timer != null

func cancel_hit_stop() -> void:
	if impact_timer:
		impact_timer.timeout.disconnect(cancel_hit_stop)
		impact_timer = null
		Engine.time_scale = previous_time_scale

func configure_level(definition: LevelDefinition) -> void:
	level = definition if definition else LevelDefinition.new()

func begin(level_treasures: Array[String] = [], definition: LevelDefinition = null) -> void:
	configure_level(definition)
	cancel_hit_stop()
	health = 3
	counts = [0,0,0]
	Audio.reset_pickup_chains()
	treasure_ids.assign(level_treasures)
	sync_treasure_rating()
	complete = false
	goal_bonus = 0
	medals.clear()
	medal_total = 0
	Powers.begin()
	run_time = 0.0
	splits.clear()
	var record: Dictionary = Save.data.get_value(level.save_section, "melhor_partida_com_parciais", {})
	split_reference = record.get("parciais", {})
	checkpoint_delta = NAN
	checkpoint = level.spawn
	changed.emit()
func activate_checkpoint(point: Vector3, checkpoint_name: StringName = &"Checkpoint") -> void:
	checkpoint = point
	checkpoint_delta = NAN
	if not complete and not splits.has(checkpoint_name):
		splits[checkpoint_name] = run_time
		if split_reference.has(checkpoint_name):
			checkpoint_delta = run_time - float(split_reference[checkpoint_name])
	checkpoint_activated.emit()
	Save.schedule_flush()

func collect(kind: int, completes_level := true, bonus := 0, amount := 1) -> void:
	if kind == 2 and completes_level:
		if complete:
			return
		goal_bonus = bonus
		counts[1] += goal_bonus
	var rewards_before := floori(counts[1] / float(COINS_PER_REWARD))
	counts[kind] += amount
	if kind == 1 and floori(counts[1] / float(COINS_PER_REWARD)) > rewards_before:
		grant_coin_reward()
	Audio.play(&"coin" if kind == 1 else &"crystal")
	changed.emit()
	sync_treasure_rating()
	collected.emit(kind)
	if kind == 2 and completes_level:
		finish_level()

func register_medal(_id: String) -> void:
	medal_total += 1
	changed.emit()

func collect_medal(id: String) -> void:
	if medals.has(id):
		return
	medals[id] = true
	var best := int(Save.data.get_value(level.save_section, "medalhas", 0))
	if medals.size() > best:
		Save.write(level.save_section, "medalhas", medals.size())
		Save.schedule_flush()
	var all := medals.size() == medal_total
	if all:
		health = 3
	Audio.play(&"reward" if all else &"medal")
	changed.emit()
	medal_found.emit(medals.size(), medal_total)

func medal_progress() -> String:
	return "%d/%d" % [medals.size(), medal_total]

func grant_coin_reward() -> void:
	coin_reward.emit(_heal_one())

## Five enemies in a row without landing, or with a single kicked stone.
func grant_chain_reward() -> void:
	var healed := _heal_one()
	changed.emit()
	chain_reward.emit(healed)

func _heal_one() -> bool:
	var healed := health < 3
	if healed:
		health += 1
	Audio.play(&"reward")
	return healed

func sync_treasure_rating() -> void:
	var stars := treasure_stars()
	if stars != int(Save.data.get_value(level.save_section, "estrelas", 0)):
		Save.write(level.save_section, "estrelas", stars)
		Save.schedule_flush()

func finish_level() -> void:
	if not complete:
		complete = true
		Audio.stop_music()
		Audio.play(&"victory")
		Save.write(level.save_section,"concluido",true)
		Save.write(level.save_section,"recorde",maxi(counts[0],int(Save.data.get_value(level.save_section,"recorde",0))))
		splits[&"Conclusão"] = run_time
		if run_time > 0.0:
			var best_time := float(Save.data.get_value(level.save_section, "melhor_tempo", INF))
			if run_time < best_time:
				Save.write(level.save_section, "melhor_tempo", run_time)
			var record: Dictionary = Save.data.get_value(level.save_section, "melhor_partida_com_parciais", {})
			if run_time < float(record.get("total", INF)):
				Save.write(level.save_section, "melhor_partida_com_parciais", {
					"total": run_time, "parciais": splits.duplicate(),
				})
			if OS.is_debug_build():
				append_run_log()
		Save.flush()
		finished.emit()

func append_run_log() -> void:
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(RUN_LOG_PATH) else FileAccess.WRITE
	var log_file := FileAccess.open(RUN_LOG_PATH, mode)
	if log_file == null:
		push_warning("Falha ao abrir o registro de partidas (%s)" % error_string(FileAccess.get_open_error()))
		return
	log_file.seek_end()
	log_file.store_line(JSON.stringify({
		"data": Time.get_datetime_string_from_system(true) + "Z",
		"total": run_time,
		"splits": splits,
	}, "", false))
