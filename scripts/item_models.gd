extends RefCounted
## Modelos 3D para el visor del inventario: el del ítem si tiene archivo, o una
## malla primitiva de respaldo.


static func build(item: Dictionary) -> Node3D:
	var path: String = item.get("mesh_scene_path", "")
	if not path.is_empty() and ResourceLoader.exists(path):
		var model: Node3D = load(path).instantiate()
		var texture: String = item.get("texture_path", "")
		if ResourceLoader.exists(texture):
			# Los FBX de "Street Furniture" no traen la textura enlazada.
			var material := _material(Color.WHITE)
			material.albedo_texture = load(texture)
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = material
		return model
	match item.id:
		"llave":
			return _key()
		"nota":
			return _paper()
	var box := Node3D.new()
	_box(box, Vector3.ONE * 0.3, Vector3.ZERO, _material(Color(0.5, 0.45, 0.35)))
	return box


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return material


static func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)


static func _key() -> Node3D:
	var key := Node3D.new()
	var rust := _material(Color(0.66, 0.38, 0.17))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.08
	ring.outer_radius = 0.17
	ring.rings = 10
	ring.ring_segments = 5
	ring.material = rust
	var node := MeshInstance3D.new()
	node.mesh = ring
	node.position = Vector3(-0.3, 0.0, 0.0)
	node.rotation.x = PI / 2
	key.add_child(node)
	_box(key, Vector3(0.55, 0.07, 0.07), Vector3(0.1, 0.0, 0.0), rust)
	_box(key, Vector3(0.07, 0.17, 0.06), Vector3(0.33, -0.1, 0.0), rust)
	_box(key, Vector3(0.07, 0.11, 0.06), Vector3(0.19, -0.07, 0.0), rust)
	return key


static func _paper() -> Node3D:
	var paper := Node3D.new()
	_box(paper, Vector3(0.6, 0.8, 0.012), Vector3.ZERO, _material(Color(0.83, 0.79, 0.66)))
	var ink := _material(Color(0.2, 0.18, 0.17))
	for i in 6:
		var width := 0.44 - (i % 3) * 0.07
		_box(paper, Vector3(width, 0.025, 0.004), Vector3((width - 0.44) / 2.0, 0.24 - i * 0.09, 0.009), ink)
	return paper
