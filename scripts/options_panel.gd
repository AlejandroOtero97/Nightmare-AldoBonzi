extends PanelContainer
## Ventana de opciones compartida por el menú principal y la pausa.
## Los cambios se aplican y guardan al momento a través de GameSettings.

signal closed

@onready var _brightness: HSlider = %Brightness
@onready var _brightness_value: Label = %BrightnessValue
@onready var _sensitivity: HSlider = %Sensitivity
@onready var _sensitivity_value: Label = %SensitivityValue
@onready var _ambient: HSlider = %Ambient
@onready var _ambient_value: Label = %AmbientValue
@onready var _steps: HSlider = %Steps
@onready var _grain: HSlider = %Grain
@onready var _grain_value: Label = %GrainValue
@onready var _ui: HSlider = %UiVolume
@onready var _ui_value: Label = %UiVolumeValue
@onready var _tabs: TabContainer = %Tabs
@onready var _steps_value: Label = %StepsValue
@onready var _fullscreen: CheckBox = %Fullscreen
@onready var _back: Button = %Back
@onready var _show_hud: CheckBox = %ShowHud
# Por ruta y no por nombre global: así el script compila también desde tools/.
@onready var _settings: Node = get_node("/root/GameSettings")


func _ready() -> void:
	hide()
	_sync()
	_brightness.value_changed.connect(func(value: float) -> void: _settings.brightness = value)
	_sensitivity.value_changed.connect(func(value: float) -> void: _settings.mouse_sensitivity = value)
	_ambient.value_changed.connect(func(value: float) -> void: _settings.ambient_volume = value)
	_steps.value_changed.connect(func(value: float) -> void: _settings.footsteps_volume = value)
	_fullscreen.toggled.connect(func(pressed: bool) -> void: _settings.fullscreen = pressed)
	_show_hud.toggled.connect(func(pressed: bool) -> void: _settings.show_hud = pressed)
	_ui.value_changed.connect(func(value: float) -> void: _settings.ui_volume = value)
	_grain.value_changed.connect(func(value: float) -> void: _settings.film_grain = value)
	_back.set_meta("ui_sound", "cancel")
	_back.pressed.connect(close)
	_settings.changed.connect(_sync)


func open() -> void:
	_sync()
	_tabs.current_tab = 0
	show()
	_back.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _sync() -> void:
	_brightness.set_value_no_signal(_settings.brightness)
	_brightness_value.text = "%.2f" % _settings.brightness
	_sensitivity.set_value_no_signal(_settings.mouse_sensitivity)
	_sensitivity_value.text = "%.4f" % _settings.mouse_sensitivity
	_ambient.set_value_no_signal(_settings.ambient_volume)
	_ambient_value.text = "%d%%" % roundi(_settings.ambient_volume * 100.0)
	_steps.set_value_no_signal(_settings.footsteps_volume)
	_steps_value.text = "%d%%" % roundi(_settings.footsteps_volume * 100.0)
	_fullscreen.set_pressed_no_signal(_settings.fullscreen)
	_show_hud.set_pressed_no_signal(_settings.show_hud)
	_grain.set_value_no_signal(_settings.film_grain)
	_grain_value.text = "%d%%" % roundi(_settings.film_grain * 100.0)
	_ui.set_value_no_signal(_settings.ui_volume)
	_ui_value.text = "%d%%" % roundi(_settings.ui_volume * 100.0)
