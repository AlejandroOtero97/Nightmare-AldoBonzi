extends Sprite3D
## Destello de ítem al estilo Silent Hill: un punto de luz que respira apenas y
## cada tanto da un fogonazo corto.

@export var color := Color(1.0, 0.94, 0.72)
@export var diameter := 0.26
## Segundos entre fogonazos.
@export var interval := 2.2

static var _gradient: GradientTexture2D

var _material := StandardMaterial3D.new()
var _clock := 0.0


func _ready() -> void:
	if _gradient == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
		_gradient = GradientTexture2D.new()
		_gradient.gradient = gradient
		_gradient.width = 48
		_gradient.height = 48
		_gradient.fill = GradientTexture2D.FILL_RADIAL
		_gradient.fill_from = Vector2(0.5, 0.5)
		_gradient.fill_to = Vector2(1.0, 0.5)
	texture = _gradient
	pixel_size = diameter / 48.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_material.billboard_keep_scale = true
	_material.disable_fog = true
	_material.albedo_texture = _gradient
	material_override = _material
	_clock = randf() * interval


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, interval)
	# Fogonazo en el primer tercio de segundo; el resto, un brillo tenue.
	var flash := sin(clampf(_clock / 0.35, 0.0, 1.0) * PI)
	var idle := 0.12 + 0.05 * sin(_clock * TAU / interval)
	_material.albedo_color = Color(color, idle + flash * 0.85)
	scale = Vector3.ONE * (0.65 + flash * 0.75)
