extends Control
## Introducción narrativa: una línea por vez, escrita como a máquina. Clic,
## Espacio o Enter completan la línea o pasan a la siguiente.

const NEXT_SCENE := "res://scenes/night_street.tscn"
const LINES := [
	"After weeks of relentless, exhausting work, your mind is completely drained.",
	"You haven't spoken to your family in a long time, and the silence weighs heavier every day.",
	"It's finally Friday night. The workweek is over, and all you want is to reach your bed and get some sleep.",
	"And so, the story begins...",
]

@export var chars_per_second := 28.0
## Silencio antes de la última línea (segundos).
@export var final_pause := 1.4
@export var fade_time := 1.2

@onready var _text: Label = $Text
@onready var _hint: Label = $Hint
@onready var _shade: ColorRect = $Shade
@onready var _audio: Node = get_node("/root/UiAudio")

var _line := 0
var _typed := 0.0
var _wait := 0.6
var _leaving := false
var _time := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_line(0)


func _process(delta: float) -> void:
	_time += delta
	if _wait > 0.0:
		_wait -= delta
		return
	var total := _text.text.length()
	if _text.visible_characters < total:
		_typed = minf(_typed + chars_per_second * delta, total)
		var count := int(_typed)
		if count > _text.visible_characters:
			if _text.text[count - 1] != " ":
				_audio.play("type", randf_range(0.9, 1.12))
			_text.visible_characters = count
	_hint.visible = _text.visible_characters >= total and not _leaving
	_hint.modulate.a = 0.55 + 0.45 * sin(_time * 3.0)


func _unhandled_input(event: InputEvent) -> void:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not click and not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	if _leaving or _wait > 0.0:
		return
	if _text.visible_characters < _text.text.length():
		_typed = _text.text.length()
		_text.visible_characters = _text.text.length()
	elif _line + 1 < LINES.size():
		_show_line(_line + 1)
	else:
		_leave()


func _show_line(index: int) -> void:
	_line = index
	_text.text = LINES[index]
	_text.visible_characters = 0
	_typed = 0.0
	_hint.hide()
	if index == LINES.size() - 1:
		_wait = final_pause


func _leave() -> void:
	_leaving = true
	_hint.hide()
	# Capturar dentro del clic: el navegador no lo permite después.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_node("/root/InventoryManager").intro_pending = true
	await create_tween().tween_property(_shade, "color:a", 1.0, fade_time).finished
	get_tree().change_scene_to_file(NEXT_SCENE)
