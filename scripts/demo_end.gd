extends CanvasLayer
## Final de la demo: fundido a negro, dos líneas escritas a máquina y el botón
## para volver al menú. Un clic completa el texto y adelanta el botón.

const MAIN_MENU := "res://scenes/main_menu.tscn"

@export var fade_time := 1.5
@export var chars_per_second := 18.0
## Segundos desde que termina el texto hasta que aparece el botón.
@export var button_delay := 2.5

@onready var _shade: ColorRect = $Shade
@onready var _lines: Array[Label] = [$Text/Title, $Text/Thanks]
@onready var _back: Button = $Back
@onready var _audio: Node = get_node("/root/UiAudio")

var _typed := 0.0
var _waited := 0.0
var _faded := false


func _ready() -> void:
	_back.pressed.connect(_on_back)
	var tween := create_tween()
	tween.tween_property(_shade, "color:a", 1.0, fade_time).from(0.0)
	tween.tween_interval(0.5)
	tween.tween_callback(func() -> void: _faded = true)


func _process(delta: float) -> void:
	if not _faded or _back.visible:
		return
	for line in _lines:
		var total := line.text.length()
		if line.visible_characters < total:
			_typed = minf(_typed + chars_per_second * delta, total)
			if int(_typed) > line.visible_characters:
				line.visible_characters = int(_typed)
				if line.text[line.visible_characters - 1] != " ":
					_audio.play("type", randf_range(0.9, 1.12))
				if line.visible_characters == total:
					_typed = 0.0
			return
	_waited += delta
	if _waited >= button_delay:
		_show_button()


func _input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not _faded or _back.visible or not (click or event.is_action_pressed("ui_accept")):
		return
	get_viewport().set_input_as_handled()
	for line in _lines:
		line.visible_characters = line.text.length()
	_show_button()


func _show_button() -> void:
	_back.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_back() -> void:
	get_node("/root/InventoryManager").reset()
	get_tree().change_scene_to_file(MAIN_MENU)
