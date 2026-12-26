extends Node
## Al iniciar, sustituye los materiales de todas las mallas bajo el nodo padre
## por el shader PSX, conservando textura, color y UVs del original.

const PSX_SHADER := preload("res://shaders/psx_retro.gdshader")
const PSX_SHADER_DOUBLE_SIDED := preload("res://shaders/psx_retro_double_sided.gdshader")

## Grupos de suelo: sus polígonos grandes, vistos de cerca, se retuercen con el
## mapeo afín, así que se les aplica mucho menos.
@export var ground_groups: PackedStringArray = ["Road", "Ground"]
@export var ground_affine_strength := 0.02
## Sin temblor de vértices en el suelo: en perspectiva rasante hace parpadear las
## capas muy juntas (césped y senderos sobre la vereda).
@export var ground_snap := true
## Grupos que se desvanecen al acercarse a la cámara (metros: nada / completo).
@export var fade_groups: PackedStringArray = ["Vegetation"]
@export var fade_distance := Vector2(0.85, 1.5)
## Alturas donde las paredes se oscurecen (piso y techo).
@export var floor_height := -1000.0
@export var ceiling_height := 1000.0
@export_range(0.0, 1.0) var relief := 0.22
@export_range(0.0, 1.0) var corner_shade := 0.4

var _cache := {}


func _ready() -> void:
	# Diferido: así los hijos (p. ej. el jugador) ya prepararon sus materiales.
	_apply.call_deferred()


func _apply() -> void:
	for mesh_instance in get_parent().find_children("*", "MeshInstance3D", true, false):
		if mesh_instance.mesh == null:
			continue
		var replacements := {}
		var is_ground := _is_in(mesh_instance, ground_groups)
		var fades := _is_in(mesh_instance, fade_groups)
		for i in mesh_instance.mesh.get_surface_count():
			var source = mesh_instance.get_active_material(i)
			# Los materiales sin sombreado (bombillas) se dejan como están.
			if source is BaseMaterial3D and source.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
				replacements[i] = _convert(source, is_ground, fades)
		if replacements.is_empty():
			continue
		mesh_instance.material_override = null
		for i in replacements:
			mesh_instance.set_surface_override_material(i, replacements[i])


func _is_in(node: Node, group_names: PackedStringArray) -> bool:
	for group_name in group_names:
		var group := get_parent().get_node_or_null(group_name)
		if group and group.is_ancestor_of(node):
			return true
	return false


func _convert(source: BaseMaterial3D, is_ground: bool, fades: bool) -> ShaderMaterial:
	var key := [source, is_ground, fades]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	var double_sided := source.cull_mode == BaseMaterial3D.CULL_DISABLED
	material.shader = PSX_SHADER_DOUBLE_SIDED if double_sided else PSX_SHADER
	if source.albedo_texture:
		material.set_shader_parameter("albedo_tex", source.albedo_texture)
	material.set_shader_parameter("albedo_color", source.albedo_color)
	material.set_shader_parameter("uv_scale", Vector2(source.uv1_scale.x, source.uv1_scale.y))
	material.set_shader_parameter("uv_offset", Vector2(source.uv1_offset.x, source.uv1_offset.y))
	if source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		material.set_shader_parameter("alpha_cut", 0.5)
	if is_ground:
		material.set_shader_parameter("affine_strength", ground_affine_strength)
		if not ground_snap:
			# Rejilla tan fina que el ajuste deja de notarse.
			material.set_shader_parameter("snap_resolution", Vector2(16384, 16384))
	if fades and double_sided:
		material.set_shader_parameter("fade_start", fade_distance.x)
		material.set_shader_parameter("fade_end", fade_distance.y)
	material.set_shader_parameter("floor_height", floor_height)
	material.set_shader_parameter("ceiling_height", ceiling_height)
	material.set_shader_parameter("relief", relief)
	material.set_shader_parameter("corner_shade", corner_shade)
	_cache[key] = material
	return material
