extends MeshInstance3D
## Sombra de contacto: un plano con un degradado oscuro bajo un objeto.

@export var size := Vector2.ONE
@export_range(0.0, 1.0) var strength := 0.6

static var _materials := {}


func _ready() -> void:
	if not _materials.has(strength):
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(0, 0, 0, strength), Color(0, 0, 0, strength * 0.7), Color(0, 0, 0, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_texture = texture
		_materials[strength] = material
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = _materials[strength]
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
