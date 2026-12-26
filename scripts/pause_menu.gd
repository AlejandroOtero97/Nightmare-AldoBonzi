extends CanvasLayer
## Superposición de pausa (Esc). Va dentro de player.tscn, así que solo existe
## cuando se está jugando.

const MAIN_MENU := "res://scenes/main_menu.tscn"

@onready var _root: Control = $Root
@onready var _items: Control = $Root/Items
@onready var _options: Control = %OptionsPanel

var _was_captured := false


func _ready() -> void:
	%Resume.set_meta("ui_sound", "cancel")
	%Resume.pressed.connect(resume)
	%Unstuck.pressed.connect(_unstuck)
	%Options.pressed.connect(_open_options)
	%MainMenu.pressed.connect(_go_to_main_menu)
	_options.closed.connect(_items.show)
	for button in _items.get_children():
		button.mouse_entered.connect(button.grab_focus)


func _process(_delta: float) -> void:
	# En Web el navegador se queda con Esc y solo suelta el cursor: eso pausa.
	if not OS.has_feature("web"):
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Con el jugador quieto en una escena, el cursor lo soltó el propio juego.
	if _was_captured and not captured and not _root.visible and not get_tree().paused and get_parent().is_physics_processing():
		pause()
	_was_captured = captured


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if not _root.visible:
		pause()
	elif _options.visible:
		_options.close()
	else:
		resume()


func pause() -> void:
	get_node("/root/UiAudio").play("confirm")
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_options.hide()
	_items.show()
	# Sentado ante la tele o en otra escena guionada no hay de dónde destrabarse.
	%Unstuck.disabled = not get_parent().is_physics_processing()
	_root.show()


func resume() -> void:
	_root.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unstuck() -> void:
	resume()
	get_parent().unstuck()


func _open_options() -> void:
	_items.hide()
	_options.open()


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)
