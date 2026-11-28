extends Node

const PATH := "user://skybound.cfg"
var data := ConfigFile.new()
var pending := false

func _ready() -> void:
	if FileAccess.file_exists(PATH):
		data.load(PATH)

func write(section: String, key: String, value: Variant) -> void:
	data.set_value(section, key, value)
	pending = true

func claim(section: String, key: String) -> bool:
	if data.get_value(section, key, false):
		return false
	write(section, key, true)
	return true

func flush() -> Error:
	if not pending:
		return OK
	var error := data.save(PATH)
	if error == OK:
		pending = false
	else:
		push_warning("Falha ao gravar a partida (%s)" % error_string(error))
	return error

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		flush()

func _exit_tree() -> void:
	flush()
