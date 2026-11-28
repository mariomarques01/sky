extends Node3D

var autoplay := true

func _ready() -> void:
	if int(Save.data.get_value("video", "perfil", 1)) == 0:
		$Boards.amount = 3
		$Splinters.amount = 6
	$Splinters.finished.connect(queue_free)
	if autoplay:
		play()

func play() -> void:
	show()
	$Boards.restart()
	$Splinters.restart()
