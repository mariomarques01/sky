extends Control

const MENU := "res://ui/title/title_screen.tscn"
const ART := "res://ui/title/loading_screen.webp"
const BACKGROUND := Color("#21132a")

var frame := Rect2()
var art: Texture2D
var meter: ProgressBar
var message: Label
var displayed_progress := 0.0
var menu_scene: PackedScene

func _ready() -> void:
	if OS.has_feature("web"):
		# The browser shell draws the animated loader while downloading the game.
		get_tree().change_scene_to_file.call_deferred(MENU)
		return
	art = load(ART) as Texture2D
	meter = ProgressBar.new()
	add_child(meter)
	meter.show_percentage = false
	meter.max_value = 1.0
	meter.add_theme_stylebox_override("background", bar_style(Color("#351a30"), Color("#f5ad5a")))
	meter.add_theme_stylebox_override("fill", bar_style(Color("#ffbb32"), Color("#ffe39b")))
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message = Label.new()
	add_child(message)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color", Color("#fff0c3"))
	message.add_theme_font_size_override("font_size", 34)
	message.hide()
	resized.connect(layout)
	layout()
	if ResourceLoader.load_threaded_request(MENU, "PackedScene") != OK:
		show_failure()

func bar_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	return style

func layout() -> void:
	var art_size := art.get_size()
	var displayed := art_size * minf(size.x / art_size.x, size.y / art_size.y)
	frame = Rect2((size - displayed) * .5, displayed)
	meter.position = frame.position + displayed * Vector2(.315, .874)
	meter.size = displayed * Vector2(.37, .033)
	message.position = frame.position + displayed * Vector2(0, .92)
	message.size.x = displayed.x
	queue_redraw()

func _draw() -> void:
	if art == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	draw_texture_rect(art, frame, false)
	# Cover the progress indicator baked into the reference.
	var mask := Rect2(frame.position + frame.size * Vector2(.312, .859),
		frame.size * Vector2(.377, .058))
	draw_style_box(bar_style(Color("#3d203a"), Color("#3d203a")), mask)

func _process(delta: float) -> void:
	if art == null:
		return
	var target := 1.0
	if menu_scene == null:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(MENU, progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				target = float(progress[0]) if not progress.is_empty() else 0.0
			ResourceLoader.THREAD_LOAD_LOADED:
				menu_scene = ResourceLoader.load_threaded_get(MENU) as PackedScene
				if menu_scene == null:
					show_failure()
					return
			_:
				show_failure()
				return
	displayed_progress = move_toward(displayed_progress, target, delta * 4.0)
	meter.value = displayed_progress
	if menu_scene and is_equal_approx(displayed_progress, 1.0):
		set_process(false)
		get_tree().change_scene_to_packed.call_deferred(menu_scene)

func show_failure() -> void:
	set_process(false)
	message.text = "Não foi possível carregar o jogo."
	message.show()
