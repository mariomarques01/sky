extends Node

signal granted(power: StringName)
signal carrot_eaten(power: StringName)

const CARROTS := "Cenouras"
const SECTION := "Poderes"
const DETAILS := {
	&"orelhas": ["Orelhas Planadoras", "Segure Pulo ao cair para planar.", "ears"],
	&"salto_dourado": ["Salto Dourado", "Aperte Pulo mais uma vez no ar.", "jump"],
	&"dash_duplo": ["Dash Duplo", "Use Dash duas vezes antes de pousar.", "dash"],
	&"escavar": ["Escavar", "Use impacto vertical na terra macia.", "dig"],
	&"ima_cristal": ["Ímã de Cristal", "Aproxime-se de cristais dourados e moedas.", "magnet"],
}
var carrot_ids: Array[String] = []

func has(power: StringName) -> bool:
	return bool(Save.data.get_value(SECTION, power, false))

func grant(power: StringName) -> void:
	if not DETAILS.has(power) or has(power):
		return
	Save.write(SECTION, power, true)
	granted.emit(power)

func carrot_progress() -> String:
	var found := 0
	for id in carrot_ids:
		if Save.data.get_value(CARROTS, id, false):
			found += 1
	return "%d/%d" % [found, carrot_ids.size()]
