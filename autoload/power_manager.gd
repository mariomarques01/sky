extends Node

signal granted(power: StringName)
signal carrot_eaten(power: StringName)

signal reset

const COLORS := {
	&"orelhas": Color("#50ead8"),
	&"salto_dourado": Color("#ffcc57"),
	&"ima_cristal": Color("#bd7bff"),
	&"dash_duplo": Color("#65aaff"),
	&"escavar": Color("#ff8a67"),
}
const DETAILS := {
	&"orelhas": ["Orelhas Planadoras", "Segure Pulo ao cair para planar.", "ears"],
	&"salto_dourado": ["Salto Dourado", "Aperte Pulo mais uma vez no ar.", "jump"],
	&"dash_duplo": ["Dash Duplo", "Use Dash duas vezes antes de pousar.", "dash"],
	&"escavar": ["Escavar", "Use impacto vertical na terra macia.", "dig"],
	&"ima_cristal": ["Ímã de Cristal", "Aproxime-se de cristais dourados e moedas.", "magnet"],
}
var carrot_ids: Array[String] = []

var unlocked: Dictionary[StringName, bool] = {}
var collected_carrots: Dictionary[String, bool] = {}

func begin() -> void:
	unlocked.clear()
	collected_carrots.clear()
	reset.emit()

func has(power: StringName) -> bool:
	return unlocked.has(power)

func claim_carrot(id: String) -> bool:
	if collected_carrots.has(id):
		return false
	collected_carrots[id] = true
	return true

func grant(power: StringName) -> void:
	if not DETAILS.has(power) or has(power):
		return
	unlocked[power] = true
	granted.emit(power)

func carrot_progress() -> String:
	var found := 0
	for id in carrot_ids:
		if collected_carrots.has(id):
			found += 1
	return "%d/%d" % [found, carrot_ids.size()]
