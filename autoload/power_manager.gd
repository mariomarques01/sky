extends Node

signal granted(power: StringName)
signal revoked(power: StringName)
signal carrot_eaten(power: StringName)

signal reset
signal reserve_changed

const COLORS := {
	&"orelhas": Color("#50ead8"),
	&"salto_dourado": Color("#ffcc57"),
	&"ima_cristal": Color("#bd7bff"),
	&"escavar": Color("#ff8a67"),
}
const DETAILS := {
	&"orelhas": ["Orelhas Planadoras", "Segure Pulo ao cair para planar.", "ears"],
	&"salto_dourado": ["Salto Dourado", "Aperte Pulo mais uma vez no ar.", "jump"],
	&"escavar": ["Escavar", "Use impacto vertical na terra macia.", "dig"],
	&"ima_cristal": ["Ímã de Cristal", "Aproxime-se de cristais dourados e moedas.", "magnet"],
}
var reserved_power: StringName
var carrot_ids: Array[String] = []

var unlocked: Dictionary[StringName, bool] = {}
var collected_carrots: Dictionary[String, bool] = {}

func begin() -> void:
	unlocked.clear()
	collected_carrots.clear()
	reserved_power = &""
	reserve_changed.emit()
	reset.emit()

func has(power: StringName) -> bool:
	return unlocked.has(power)

func claim_carrot(id: String) -> bool:
	if collected_carrots.has(id):
		return false
	collected_carrots[id] = true
	Save.claim(Game.level.save_section, "cenoura_" + id)
	Save.schedule_flush()
	return true

func grant(power: StringName) -> void:
	if not DETAILS.has(power) or has(power):
		return
	unlocked[power] = true
	granted.emit(power)

func lose_latest() -> bool:
	if unlocked.is_empty():
		return false
	# Dictionary iteration keeps the order in which powers were granted.
	var power: StringName = unlocked.keys().back()
	unlocked.erase(power)
	revoked.emit(power)
	return true

func store(power: StringName) -> bool:
	if reserved_power != &"" or has(power) or not DETAILS.has(power):
		return false
	reserved_power = power
	reserve_changed.emit()
	return true

func use_reserve() -> StringName:
	var power := reserved_power
	if power != &"":
		reserved_power = &""
		grant(power)
		reserve_changed.emit()
	return power

func carrot_progress() -> String:
	var found := 0
	for id in carrot_ids:
		if collected_carrots.has(id):
			found += 1
	return "%d/%d" % [found, carrot_ids.size()]
