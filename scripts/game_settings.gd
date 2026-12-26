extends Node
## Singleton GameSettings: ajustes globales, guardados en user://settings.cfg y
## aplicados al instante.

signal changed
signal hud_visibility_changed(visible: bool)

const PATH := "user://settings.cfg"
const SENSITIVITY_MIN := 0.0005
const SENSITIVITY_MAX := 0.005
const BRIGHTNESS_MIN := 0.6
const BRIGHTNESS_MAX := 1.8
const ENVIRONMENT_GROUP := "settings_environment"

var mouse_sensitivity := 0.0018:
	set(value):
		mouse_sensitivity = clampf(value, SENSITIVITY_MIN, SENSITIVITY_MAX)
		_on_changed()

var brightness := 1.0:
	set(value):
		brightness = clampf(value, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
		for node in get_tree().get_nodes_in_group(ENVIRONMENT_GROUP):
			_apply_brightness(node)
		_on_changed()

var ambient_volume := 0.45:
	set(value):
		ambient_volume = clampf(value, 0.0, 1.0)
		_apply_volume(&"Ambient", ambient_volume)
		_on_changed()

var footsteps_volume := 0.50:
	set(value):
		footsteps_volume = clampf(value, 0.0, 1.0)
		_apply_volume(&"Footsteps", footsteps_volume)
		_on_changed()

var ui_volume := 0.6:
	set(value):
		ui_volume = clampf(value, 0.0, 1.0)
		_apply_volume(&"UI", ui_volume)
		_on_changed()

var film_grain := 0.5:
	set(value):
		film_grain = clampf(value, 0.0, 1.0)
		_on_changed()

var show_hud := true:
	set(value):
		show_hud = value
		hud_visibility_changed.emit(show_hud)
		_on_changed()

var fullscreen := false:
	set(value):
		fullscreen = value
		_apply_fullscreen()
		_on_changed()

var _loading := false


func _ready() -> void:
	# Los atajos de pantalla completa deben funcionar también en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	get_tree().root.size_changed.connect(_on_window_resized)
	_load()
	_apply_volume(&"Ambient", ambient_volume)
	_apply_volume(&"Footsteps", footsteps_volume)
	_apply_volume(&"UI", ui_volume)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var alt_enter := key.alt_pressed and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER)
	if key.keycode == KEY_F11 or alt_enter:
		fullscreen = not fullscreen
		get_viewport().set_input_as_handled()


func _load() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) != OK:
		return
	_loading = true
	mouse_sensitivity = config.get_value("input", "mouse_sensitivity", mouse_sensitivity)
	brightness = config.get_value("video", "brightness", brightness)
	ambient_volume = config.get_value("audio", "ambient_volume", ambient_volume)
	footsteps_volume = config.get_value("audio", "footsteps_volume", footsteps_volume)
	show_hud = config.get_value("video", "show_hud", show_hud)
	film_grain = config.get_value("video", "film_grain", film_grain)
	ui_volume = config.get_value("audio", "ui_volume", ui_volume)
	# El navegador solo permite pantalla completa tras una acción del usuario.
	if not OS.has_feature("web"):
		fullscreen = config.get_value("video", "fullscreen", fullscreen)
	_loading = false


func _save() -> void:
	var config := ConfigFile.new()
	config.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("video", "brightness", brightness)
	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("video", "show_hud", show_hud)
	config.set_value("audio", "ambient_volume", ambient_volume)
	config.set_value("audio", "footsteps_volume", footsteps_volume)
	config.set_value("audio", "ui_volume", ui_volume)
	config.set_value("video", "film_grain", film_grain)
	config.save(PATH)


func _on_changed() -> void:
	if not _loading:
		_save()
	changed.emit()


func _apply_volume(bus_name: StringName, volume: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


func _is_window_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _apply_fullscreen() -> void:
	# No tocar la ventana si ya está en el modo pedido (conserva el maximizado).
	if fullscreen == _is_window_fullscreen():
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)


func _on_window_resized() -> void:
	# En Web, Esc sale de pantalla completa sin pasar por el juego.
	if OS.has_feature("web") and fullscreen != _is_window_fullscreen():
		fullscreen = _is_window_fullscreen()


func _on_node_added(node: Node) -> void:
	if node is WorldEnvironment:
		node.add_to_group(ENVIRONMENT_GROUP)
		_apply_brightness(node)


func _apply_brightness(world: WorldEnvironment) -> void:
	if world.environment:
		world.environment.adjustment_enabled = true
		world.environment.adjustment_brightness = brightness
