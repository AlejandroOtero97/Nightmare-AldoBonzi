extends CanvasLayer
## Autoload PostFx: el post-procesado sobre el 3D en todas las escenas. Va en la
## capa 0, así los menús y el HUD (capas superiores) quedan nítidos.

const SHADER := preload("res://shaders/psx_postprocess.gdshader")
## Ruido máximo cuando el ajuste "Grano de película" está al 100 %.
const MAX_GRAIN := 0.07

var _material := ShaderMaterial.new()

@onready var _settings: Node = get_node("/root/GameSettings")


func _ready() -> void:
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material.shader = SHADER
	var screen := ColorRect.new()
	screen.material = _material
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	_settings.changed.connect(_apply)
	_apply()


func _apply() -> void:
	_material.set_shader_parameter("grain_amount", _settings.film_grain * MAX_GRAIN)
