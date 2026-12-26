extends Node
## Menú principal con la calle nocturna de fondo, recorrida por una cámara lenta.

const GAME_SCENE := "res://scenes/night_street.tscn"
const INTRO_SCENE := "res://scenes/intro_screen.tscn"

## La cámara va y viene a lo largo de la calle entre -travel y +travel (metros).
@export var travel := 48.0
## Velocidad angular del vaivén (rad/s). La velocidad punta es travel * pan_speed.
@export var pan_speed := 0.022

@onready var _camera: Camera3D = $Camera
@onready var _options: Control = %OptionsPanel
@onready var _items: Control = $UI/Root/Items
@onready var _title: Control = %Title
@onready var _glow: TextureRect = %Glow
@onready var _title_home: Vector2 = _title.position

# Fase inicial: cerca de un extremo, ya avanzando.
var _time := 0.0


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_add_background()
	_move_camera()
	_camera.make_current()

	%Play.pressed.connect(_play)
	%Options.pressed.connect(_open_options)
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	# En un navegador no hay nada que cerrar.
	%Quit.visible = not OS.has_feature("web")
	_options.closed.connect(_items.show)
	for button in _items.get_children():
		button.mouse_entered.connect(button.grab_focus)


func _process(delta: float) -> void:
	_time += delta
	_move_camera()
	_animate_title()


# El título respira y el resplandor de atrás late de forma irregular: ondas de
# periodos que no coinciden y, cada tanto, un bajón como de tubo gastado.
func _animate_title() -> void:
	var pulse := sin(_time * 1.3) * 0.6 + sin(_time * 2.9 + 1.7) * 0.25 + sin(_time * 7.3) * 0.08
	var flicker := 0.25 if sin(_time * 0.83) * sin(_time * 13.0) > 0.93 else 0.0
	_glow.modulate.a = clampf(0.78 + pulse * 0.24 - flicker, 0.0, 1.0)
	_glow.scale = Vector2.ONE * (1.0 + pulse * 0.035)
	_title.position = _title_home + Vector2(sin(_time * 0.47) * 1.2, sin(_time * 0.9) * 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _options.visible:
		_options.close()


func _add_background() -> void:
	var street: Node = load(GAME_SCENE).instantiate()
	# El jugador se quita antes de entrar al árbol: así no captura el mouse.
	var player := street.get_node_or_null("Player")
	if player:
		street.remove_child(player)
		player.free()
	# El 56 ya viene de frente al abrir el juego, y no se detiene ni acecha.
	var bus := street.get_node_or_null("Bus56")
	if bus:
		bus.stalker = false
		bus.initial_z = 14.0
		bus.cruise_speed = 3.5
	add_child(street)


func _move_camera() -> void:
	var phase := 1.25 + _time * pan_speed
	_camera.position = Vector3(1.8 + sin(_time * 0.07), 2.3, sin(phase) * travel)
	_camera.rotation = Vector3(
		deg_to_rad(5.0 + sin(_time * 0.11) * 2.0),
		deg_to_rad(sin(_time * 0.05) * 14.0),
		0.0)


func _play() -> void:
	get_node("/root/InventoryManager").reset()
	get_tree().change_scene_to_file(INTRO_SCENE)


func _open_options() -> void:
	_items.hide()
	_options.open()
