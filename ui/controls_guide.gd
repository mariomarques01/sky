extends GridContainer

## Every move on its own card: name, what it does and how to do it.
const Style = preload("res://ui/hud_style.gd")
const MOVES := [
	["Mover", "Direcional ou [A] [D]"],
	["Pular", "[Pulo] ou [Espaço] · Repita no ar para o pulo duplo"],
	["Rolar", "[Rolo] ou [X] · Derruba inimigos e quebra caixas"],
	["Disparada", "Correndo, segure [Rolo] ou [X] · Mais velocidade e salto mais alto"],
	["Giro", "No ar, [Rolo] ou [X] · Quica em qualquer inimigo, até nos espinhos"],
	["Casco", "Pise para ele se fechar e encoste para chutar"],
	["Sequência", "Cinco inimigos sem tocar o chão valem um coração"],
	["Agachar e deslizar", "[↓] ou [S] · Correndo, o coelho desliza"],
	["Bordas", "Pule em direção à quina: o coelho se segura e sobe"],
	["Paredes", "Encoste no ar e aperte [Pulo] para saltar de volta"],
	["Impacto vertical", "No ar, [↓] ou [S]"],
	["Cipó", "[↑] para agarrar e [Pulo] para soltar"],
	["Canhão", "[Pulo] dispara"],
	["Toca", "[↓] sobre a entrada"],
	["Lanterna", "Bata a cabeça por baixo para tirar moedas"],
	["Botão do Sol", "Pise para revelar o caminho por alguns segundos"],
	["Cenoura-Cometa", "Derrote inimigos só de encostar por 9 segundos"],
	["30 moedas", "Um coração. Com a vida cheia, uma Casca de Cristal"],
	["Reserva", "Agache ao pegar uma cenoura para guardá-la. Use com [R] ou um toque"],
]
var text: String:
	get:
		var lines := PackedStringArray()
		for move: Array in MOVES:
			lines.append("%s · %s" % [move[0], move[1]])
		return "\n".join(lines)
var details: Array[HFlowContainer] = []
var names: Array[Label] = []

func _init() -> void:
	add_theme_constant_override("h_separation", 12)
	add_theme_constant_override("v_separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for move: Array in MOVES:
		var card := PanelContainer.new()
		var face := Style.panel(Color("#1a1b25e0"), Color("#5c4a36"), 18)
		face.set_border_width_all(2)
		face.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", face)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(card)
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 2)
		card.add_child(column)
		var name_label := Label.new()
		name_label.text = move[0]
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(name_label)
		names.append(name_label)
		var flow := HFlowContainer.new()
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(flow)
		details.append(flow)
	fit(24, 2)

func fit(px: int, column_count: int) -> void:
	columns = column_count
	for index in MOVES.size():
		Style.label(names[index], roundi(px * 1.15), Style.GOLD)
		Style.fill_words(details[index], MOVES[index][1], px)
