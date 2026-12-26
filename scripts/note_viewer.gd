extends CanvasLayer
## Hoja en pantalla para leer una nota: pausa la partida y libera el cursor.
## Se cierra con el botón, E o Esc.

const THEME := preload("res://ui/menu_theme.tres")
const INK := Color(0.13, 0.1, 0.08)
const PAPER := preload("res://Assets/note_paper_bg.png")

var title := ""
var text := ""


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var root := Control.new()
	root.theme = THEME
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	# La hoja es la textura: bordes rotos y arrugas, sin marco de interfaz.
	var sheet := TextureRect.new()
	sheet.texture = PAPER
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	center.add_child(sheet)
	var margins := MarginContainer.new()
	margins.set_anchors_preset(Control.PRESET_FULL_RECT)
	for margin in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + margin, 30)
	sheet.add_child(margins)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	margins.add_child(rows)

	if not title.is_empty():
		rows.add_child(_label(title.to_upper(), 14))
	var body := _label(text, 11)
	body.custom_minimum_size = Vector2(220, 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(body)
	var button := Button.new()
	button.text = "Close  [E / Esc]"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.set_meta("ui_sound", "cancel")
	button.pressed.connect(close)
	rows.add_child(button)


func _label(content: String, size: int) -> Label:
	var label := Label.new()
	label.text = content
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", INK)
	label.add_theme_font_size_override("font_size", size)
	return label


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_node("/root/UiAudio").play("cancel")
		close()
	elif event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()


func close() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
