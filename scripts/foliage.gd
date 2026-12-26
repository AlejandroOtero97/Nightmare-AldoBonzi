@tool
extends Node3D
## Asigna la textura a los FBX que no la traen enlazada (árboles, arbustos y
## "Street Furniture").

@export var texture: Texture2D
## Altura mínima (m) a la que empieza la copa: se estira el tronco para que las
## hojas queden por encima de la cámara. 0 = sin cambios.
@export var clearance := 0.0
## Matiz de las hojas, para que no todos los verdes sean iguales.
@export var tint := Color.WHITE
# Un material por textura y matiz, compartido entre los árboles que los usan.
static var _materials := {}
static var _raised := {}


func _ready() -> void:
	if texture == null:
		return
	var key := [texture, tint]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = texture
		material.albedo_color = tint
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = material
	for mesh_instance in find_children("*", "MeshInstance3D", true, false):
		mesh_instance.material_override = _materials[key]
		# En el editor no se toca la malla: quedaría guardada en la escena.
		if clearance > 0.0 and not Engine.is_editor_hint():
			_raise_crown(mesh_instance)


# Los modelos son planos cruzados con la copa desde muy abajo. Se desplaza su
# borde inferior hacia arriba sin cambiar la altura total.
func _raise_crown(mesh_instance: MeshInstance3D) -> void:
	var to_model := Transform3D.IDENTITY
	var node: Node3D = mesh_instance
	while node != self:
		to_model = node.transform * to_model
		node = node.get_parent()
	var wanted := clearance / scale.y
	var key := [mesh_instance.mesh, snappedf(wanted, 0.05)]
	if not _raised.has(key):
		_raised[key] = _remap(mesh_instance.mesh, to_model, wanted)
	mesh_instance.mesh = _raised[key]


func _remap(mesh: Mesh, to_model: Transform3D, wanted: float) -> Mesh:
	var bounds := to_model * mesh.get_aabb()
	var top := bounds.end.y
	var half := maxf(bounds.size.x, bounds.size.z) * 0.5
	# La copa son los vértices alejados del eje; su punto más bajo es el borde.
	var knee := top
	for surface in mesh.get_surface_count():
		for vertex in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var p: Vector3 = to_model * vertex
			if Vector2(p.x, p.z).length() > half * 0.5:
				knee = minf(knee, p.y)
	if knee >= wanted or knee <= 0.01 or wanted >= top:
		return mesh
	var result := ArrayMesh.new()
	var to_mesh := to_model.affine_inverse()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var p := to_model * vertices[i]
			p.y = p.y * wanted / knee if p.y <= knee else remap(p.y, knee, top, wanted, top)
			vertices[i] = to_mesh * p
		arrays[Mesh.ARRAY_VERTEX] = vertices
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, mesh.surface_get_material(surface))
	return result
