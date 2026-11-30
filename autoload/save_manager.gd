extends Node

const PATH := "user://skybound.cfg"
var data := ConfigFile.new()
var pending := false
var flush_timer: SceneTreeTimer
var writer: Thread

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

func schedule_flush() -> void:
	if not pending or flush_timer:
		return
	flush_timer = get_tree().create_timer(.4, true, false, true)
	flush_timer.timeout.connect(_flush_in_background)

func _flush_in_background() -> void:
	flush_timer = null
	if writer and writer.is_alive():
		schedule_flush()
		return
	_finish_writer()
	if not pending:
		return
	if OS.has_feature("web"):
		flush()
		return
	writer = Thread.new()
	var status := writer.start(_save_snapshot.bind(data.encode_to_text()))
	if status == OK:
		pending = false
	else:
		writer = null
		flush()

static func _save_snapshot(snapshot: String) -> Error:
	var config := ConfigFile.new()
	var status := config.parse(snapshot)
	return config.save(PATH) if status == OK else status

func _finish_writer() -> void:
	if writer:
		var status: Error = writer.wait_to_finish()
		writer = null
		if status != OK:
			pending = true
			push_warning("Falha ao gravar a partida (%s)" % error_string(status))

func flush() -> Error:
	_finish_writer()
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
