extends Sprite3D
## Halo falso alrededor de una fuente de luz: un billboard sumado a la imagen,
## como si la neblina dispersara el brillo.

@export var color := Color(1.0, 0.68, 0.32)
@export var diameter := 1.8
@export_range(0.0, 1.0) var strength := 0.3

static var _gradient: GradientTexture2D


func _ready() -> void:
	if _gradient == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_gradient = GradientTexture2D.new()
		_gradient.gradient = gradient
		_gradient.width = 64
		_gradient.height = 64
		_gradient.fill = GradientTexture2D.FILL_RADIAL
		_gradient.fill_from = Vector2(0.5, 0.5)
		_gradient.fill_to = Vector2(1.0, 0.5)
	texture = _gradient
	pixel_size = diameter / 64.0
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.disable_fog = true
	material.albedo_texture = _gradient
	material.albedo_color = Color(color, strength)
	# De cerca se apaga, para que no tape la pantalla.
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 0.6
	material.distance_fade_max_distance = 4.0
	material_override = material
