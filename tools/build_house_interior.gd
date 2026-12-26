extends SceneTree
## Regenera scenes/house_interior.tscn. SOBRESCRIBE la escena.
##   godot --path . --script res://tools/build_house_interior.gd
##
## Planta (metros): living x -5..5, z 0..6.5 (puerta de calle en z = 6.5);
## detrás, cocina x -5..0 y dormitorio x 0..5, z -6..0; baño x -7.8..-5, z 0.5..3.9.

const DEMO := "res://Assets/Assets nuevos/Objects_Interior(Village)_Demo/Objects_Interior(Village)_Demo/"
const TRAILER := "res://Assets/Assets nuevos/Trailer_Park/Trailer_Park/"
const SOUNDS := "res://Assets/Sounds/"
const EXTRACTED := "res://models/extracted/"
const HEIGHT := 2.7
const DOOR_WIDTH := 1.2
const DOOR_HEIGHT := 2.3
# Tamaño del televisor respecto del modelo.
const TV_SCALE := 1.3

var scene: Node3D
var groups := {}
var materials := {}
var sources := {}
# Cajas de los muebles sólidos, para comprobar que no se pisen.
var solids := []
# Cajas de los muebles que usa la rutina de la noche.
var boxes := {}


func _init() -> void:
	scene = Node3D.new()
	scene.name = "HouseInterior"
	root.add_child(scene)

	shell()
	living()
	kitchen()
	bedroom()
	bathroom()
	exit_door()
	decorate()
	kitchen_note()
	check_layout()
	routine()
	environment()
	safe_spots()

	var player = load("res://scenes/player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	add(scene, player)
	player.objective = "Heat up some food in the microwave"
	player.position = Vector3(0, 0.05, 5.4)

	var spawn = Marker3D.new()
	spawn.name = "SpawnDoor"
	add(scene, spawn)
	spawn.position = player.position

	var psx = Node.new()
	psx.name = "PsxMaterials"
	psx.set_script(load("res://scripts/psx_materials.gd"))
	psx.floor_height = 0.0
	psx.ceiling_height = HEIGHT
	add(scene, psx)

	var packed = PackedScene.new()
	packed.pack(scene)
	var error = ResourceSaver.save(packed, "res://scenes/house_interior.tscn")
	print("house_interior.tscn: ", error_string(error))
	quit()


# ---------------------------------------------------------------- utilidades

func add(parent: Node, node: Node) -> Node:
	parent.add_child(node, true)
	node.owner = scene
	return node


func group(group_name: String) -> Node3D:
	if not groups.has(group_name):
		var node = Node3D.new()
		node.name = group_name
		groups[group_name] = add(scene, node)
	return groups[group_name]


func material(color: Color, texture: String = "", tiles := Vector2.ONE) -> StandardMaterial3D:
	var key = [color, texture, tiles]
	if not materials.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = color
		if texture:
			m.albedo_texture = load(DEMO + "Textures/" + texture)
		m.uv1_scale = Vector3(tiles.x, tiles.y, 1)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		materials[key] = m
	return materials[key]


func mesh_node(group_name: String, mesh: Mesh, at: Vector3, yaw := 0.0) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	add(group(group_name), node)
	node.position = at
	node.rotation.y = yaw
	return node


# Paño subdividido (para que el mapeo afín no lo deforme) que mira hacia `normal`.
func panel(group_name: String, center: Vector3, size: Vector2, normal: Vector3, mat: Material) -> void:
	var mesh = PlaneMesh.new()
	mesh.size = size
	mesh.subdivide_width = int(size.x * 2)
	mesh.subdivide_depth = int(size.y * 2)
	mesh.material = mat
	if normal.y == 0.0:
		mesh.orientation = PlaneMesh.FACE_Z
	elif normal.y < 0.0:
		mesh.flip_faces = true
	mesh_node(group_name, mesh, center, atan2(normal.x, normal.z) if normal.y == 0.0 else 0.0)


func box(group_name: String, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mesh_node(group_name, mesh, at)


func body(at: Vector3, size: Vector3, surface := "") -> void:
	var static_body = StaticBody3D.new()
	static_body.name = "Body"
	add(group("Collisions"), static_body)
	static_body.position = at
	if surface:
		static_body.set_meta("surface", surface)
	var shape = BoxShape3D.new()
	shape.size = size
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(static_body, collision)


# ---------------------------------------------------------------- muebles

# Malla de un muestrario FBX, con su transformación dentro del archivo.
func source(file: String, mesh_name: String) -> Dictionary:
	if not sources.has(file):
		var folder = DEMO + "Models/Objects_Interior(Village)_Demo.fbx" if file == "demo" else TRAILER + "Models/Trailer_Park_Props.fbx"
		sources[file] = load(folder).instantiate()
	var model: Node = sources[file]
	var found: MeshInstance3D = model.find_child(mesh_name, true, false)
	var transform: Transform3D = found.transform
	var parent = found.get_parent()
	while parent != model:
		transform = parent.transform * transform
		parent = parent.get_parent()
	var path = EXTRACTED + "house_" + mesh_name.validate_filename().replace(" ", "_") + ".res"
	if not ResourceLoader.has_cached(path):
		var mesh: Mesh = found.mesh.duplicate()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, found.get_active_material(i))
		DirAccess.make_dir_recursive_absolute(EXTRACTED)
		ResourceSaver.save(mesh, path)
		mesh.take_over_path(path)
		sources[path] = mesh
	return {"mesh": sources[path], "transform": transform}


# Coloca un mueble (una o varias mallas que conservan su posición relativa) con
# el centro de su base en `at`. Devuelve la caja que ocupa.
func furniture(file: String, names: Array, at: Vector3, yaw := 0.0, solid := true, s := Vector3.ONE) -> AABB:
	var pieces = names.map(func(n): return source(file, n))
	var bounds: AABB = pieces[0].transform * pieces[0].mesh.get_aabb()
	for piece in pieces:
		bounds = bounds.merge(piece.transform * piece.mesh.get_aabb())
	var pivot = Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	var place = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(s), at) * Transform3D(Basis.IDENTITY, -pivot)
	var result: AABB
	for i in pieces.size():
		var node = MeshInstance3D.new()
		node.name = names[i].validate_node_name()
		node.mesh = pieces[i].mesh
		node.transform = place * pieces[i].transform
		add(group("Furniture"), node)
		var occupied: AABB = node.transform * node.mesh.get_aabb()
		result = occupied if i == 0 else result.merge(occupied)
	if solid:
		block(names[0], result.get_center(), result.size)
		if result.position.y < 0.05:
			blob(result)
	return result


# Colisión de un mueble, anotada para check_layout().
func block(label: String, center: Vector3, size: Vector3) -> void:
	solids.append([label, AABB(center - size / 2.0, size)])
	body(center, size)


# Avisa por consola de muebles superpuestos o delante de una puerta.
func check_layout() -> void:
	var problems := 0
	for i in solids.size():
		for j in range(i + 1, solids.size()):
			# Las dos partes de la mesada se tocan entre sí a propósito.
			if solids[i][0] == solids[j][0] and solids[i][0] == "Counter":
				continue
			if solids[i][1].intersects(solids[j][1]):
				print("superpuestos: %s y %s" % [solids[i][0], solids[j][0]])
				problems += 1
	for door in [Vector3(-1.2, 0, 0), Vector3(1.2, 0, 0), Vector3(-5, 0, 2.2), Vector3(0, 0, 6.5)]:
		var turned: bool = is_equal_approx(door.x, -5.0)
		var size = Vector3(1.8, 1.0, 1.1) if turned else Vector3(1.1, 1.0, 1.8)
		var zone = AABB(door + Vector3.UP * 0.5 - size / 2.0, size)
		for solid in solids:
			if zone.intersects(solid[1]):
				print("puerta %s obstruida por %s" % [door, solid[0]])
				problems += 1
	print("distribución: %d muebles sólidos, %d problemas" % [solids.size(), problems])


func light(at: Vector3, energy: float, reach: float, color := Color(1.0, 0.68, 0.36)) -> void:
	var omni = OmniLight3D.new()
	omni.light_color = color
	omni.light_energy = energy
	omni.omni_range = reach
	omni.omni_attenuation = 1.2
	add(group("Lights"), omni)
	omni.position = at


func glow(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


# ---------------------------------------------------------------- habitaciones

func shell() -> void:
	# Suelos: [centro, tamaño, textura, color, superficie para los pasos]
	for room in [
		[Vector2(0, 3.25), Vector2(10, 6.5), "Wood.jpg", Color(0.75, 0.62, 0.5), "wood"],
		[Vector2(-2.5, -3), Vector2(5, 6), "Tiles_01.png", Color(0.8, 0.8, 0.76), "stone"],
		[Vector2(2.5, -3), Vector2(5, 6), "Wood_02.jpg", Color(0.7, 0.58, 0.46), "wood"],
		[Vector2(-6.4, 2.2), Vector2(2.8, 3.4), "Tiles_01.png", Color(0.66, 0.74, 0.78), "stone"],
	]:
		var center = Vector3(room[0].x, 0, room[0].y)
		panel("Ground", center, room[1], Vector3.UP, material(room[3], room[2], room[1] / 1.5))
		body(center + Vector3.DOWN * 0.1, Vector3(room[1].x, 0.2, room[1].y), room[4])
	var ceiling = Color(0.62, 0.58, 0.5)
	panel("Walls", Vector3(0, HEIGHT, 0.25), Vector2(10, 12.5), Vector3.DOWN, material(ceiling, "Concrete.jpg", Vector2(5, 6)))
	panel("Walls", Vector3(-6.4, HEIGHT, 2.2), Vector2(2.8, 3.4), Vector3.DOWN, material(ceiling, "Concrete.jpg", Vector2(1.5, 2)))

	var paper = ["WallpaperForties.jpg", Color(0.78, 0.7, 0.58)]
	var tiles = ["Tiles.jpg", Color(0.72, 0.76, 0.72)]
	var blue = ["WallpaperForties.jpg", Color(0.5, 0.56, 0.68)]
	var bath = ["Tiles.jpg", Color(0.6, 0.74, 0.8)]
	# Cada habitación viste sus paredes por dentro; [desde, hasta, normal, huecos].
	wall(Vector2(-5, 6.5), Vector2(5, 6.5), Vector3.FORWARD, [], paper)
	wall(Vector2(-5, 0), Vector2(-5, 6.5), Vector3.RIGHT, [2.2], paper)
	wall(Vector2(5, 0), Vector2(5, 6.5), Vector3.LEFT, [], paper)
	wall(Vector2(-5, 0), Vector2(5, 0), Vector3.BACK, [-1.2, 1.2], paper)
	wall(Vector2(-5, 0), Vector2(0, 0), Vector3.FORWARD, [-1.2], tiles)
	wall(Vector2(-5, -6), Vector2(-5, 0), Vector3.RIGHT, [], tiles)
	wall(Vector2(0, -6), Vector2(0, 0), Vector3.LEFT, [], tiles)
	wall(Vector2(-5, -6), Vector2(0, -6), Vector3.BACK, [], tiles)
	wall(Vector2(0, 0), Vector2(5, 0), Vector3.FORWARD, [1.2], blue)
	wall(Vector2(0, -6), Vector2(0, 0), Vector3.RIGHT, [], blue)
	wall(Vector2(5, -6), Vector2(5, 0), Vector3.LEFT, [], blue)
	wall(Vector2(0, -6), Vector2(5, -6), Vector3.BACK, [], blue)
	wall(Vector2(-7.8, 0.5), Vector2(-5, 0.5), Vector3.BACK, [], bath)
	wall(Vector2(-7.8, 3.9), Vector2(-5, 3.9), Vector3.FORWARD, [], bath)
	wall(Vector2(-7.8, 0.5), Vector2(-7.8, 3.9), Vector3.RIGHT, [], bath)
	wall(Vector2(-5, 0.5), Vector2(-5, 3.9), Vector3.LEFT, [2.2], bath)

	# Colisiones: [desde, hasta, huecos].
	for line in [
		[Vector2(-5, 6.5), Vector2(5, 6.5), []], [Vector2(5, -6), Vector2(5, 6.5), []],
		[Vector2(-5, -6), Vector2(5, -6), []], [Vector2(-5, -6), Vector2(-5, 0), []],
		[Vector2(-5, 0), Vector2(-5, 6.5), [2.2]], [Vector2(-5, 0), Vector2(5, 0), [-1.2, 1.2]],
		[Vector2(0, -6), Vector2(0, 0), []], [Vector2(-7.8, 0.5), Vector2(-5, 0.5), []],
		[Vector2(-7.8, 3.9), Vector2(-5, 3.9), []], [Vector2(-7.8, 0.5), Vector2(-7.8, 3.9), []],
	]:
		barrier(line[0], line[1], line[2])

	# Marcos de las puertas interiores.
	var frame = Vector3(DOOR_WIDTH / 1.06, 1, 1)
	for x in [-1.2, 1.2]:
		furniture("demo", ["House_Demo_004"], Vector3(x, 0, 0), 0.0, false, frame)
	furniture("demo", ["House_Demo_004"], Vector3(-5, 0, 2.2), PI / 2, false, frame)


func barrier(from: Vector2, to: Vector2, openings: Array) -> void:
	var along_x = is_equal_approx(from.y, to.y)
	var start: float = from.x if along_x else from.y
	var spans := []
	for center in openings:
		spans.append([start, center - DOOR_WIDTH / 2])
		start = center + DOOR_WIDTH / 2
	spans.append([start, to.x if along_x else to.y])
	for span in spans:
		var length: float = span[1] - span[0]
		var middle: float = (span[0] + span[1]) / 2.0
		var at = Vector3(middle if along_x else from.x, HEIGHT / 2, from.y if along_x else middle)
		body(at, Vector3(length, HEIGHT, 0.12) if along_x else Vector3(0.12, HEIGHT, length))


func wall(from: Vector2, to: Vector2, normal: Vector3, openings: Array, paint: Array) -> void:
	var along_x = is_equal_approx(from.y, to.y)
	var start = from.x if along_x else from.y
	var end = to.x if along_x else to.y
	var spans = []
	for center in openings:
		spans.append([start, center - DOOR_WIDTH / 2, 0.0])
		spans.append([center - DOOR_WIDTH / 2, center + DOOR_WIDTH / 2, DOOR_HEIGHT])
		start = center + DOOR_WIDTH / 2
	spans.append([start, end, 0.0])
	for span in spans:
		var width: float = span[1] - span[0]
		var height: float = HEIGHT - span[2]
		var middle: float = (span[0] + span[1]) / 2.0
		var at = Vector3(middle if along_x else from.x, span[2] + height / 2, from.y if along_x else middle)
		var size = Vector2(width, height)
		panel("Walls", at + normal * 0.065, size, normal, material(paint[1], paint[0], size / 1.3))
		# Zócalo.
		if span[2] == 0.0:
			var skirting = Vector3(width, 0.09, 0.02) if along_x else Vector3(0.02, 0.09, width)
			box("Walls", Vector3(at.x, 0.045, at.z) + normal * 0.075, skirting, material(Color(0.2, 0.13, 0.09)))


# Orientación de origen de los modelos (con yaw = 0): sillones y la silla 033
# miran a -X; la silla 035, cocina y heladera a +X; cajoneras a +Z; la cama
# tiene la cabecera en -Z.
func living() -> void:
	boxes.couch = furniture("props", ["Couch"], Vector3(-4.45, 0, 4.8), PI)
	panel("Furniture", Vector3(-3.0, 0.006, 4.8), Vector2(2.4, 1.9), Vector3.UP, material(Color(0.55, 0.2, 0.16), "Fabric.jpg", Vector2(2.5, 2)))
	coffee_table(Vector3(-3.0, 0, 4.8), Vector3(0.6, 0.3, 0.98))
	furniture("demo", ["Books_004"], Vector3(-3.0, 0.3, 4.7), 1.1, false)

	var dresser = furniture("demo", ["Chest_drawers"], Vector3(4.55, 0, 2.2), -PI / 2)
	var top = dresser.end.y
	furniture("demo", ["Desk_lamp"], Vector3(4.55, top, 1.85), 0.0, false)
	furniture("demo", ["Phone_01"], Vector3(4.5, top, 2.45), -PI / 2, false)
	furniture("demo", ["Books_001"], Vector3(4.55, top, 2.15), 0.4, false)
	light(Vector3(4.3, top + 0.55, 1.85), 1.6, 6.0)
	var shelf = furniture("demo", ["Chest_drawers_01_003"], Vector3(4.55, 0, 4.4), -PI / 2)
	furniture("demo", ["Radio_01"], Vector3(4.55, shelf.end.y, 4.4), -PI / 2, false)
	light(Vector3(-0.5, 2.4, 3.4), 0.7, 8.0, Color(0.9, 0.75, 0.6))


func kitchen() -> void:
	# Mesada en L contra la esquina; la cocina entra en su hueco.
	var corner = Vector3(-3.4, 0, -4.41)
	furniture("demo", ["House_Demo_028"], corner, 0.0, false)
	block("Counter", corner + Vector3(0, 0.5, -1.22), Vector3(3.06, 1.0, 0.6))
	block("Counter", corner + Vector3(-1.08, 0.5, -0.46), Vector3(0.9, 1.0, 0.92))
	block("Counter", corner + Vector3(-1.08, 0.5, 1.07), Vector3(0.9, 1.0, 0.9))
	furniture("demo", ["House_Demo_029"], Vector3(-4.55, 0, -4.1), 0.0, true, Vector3.ONE * 0.76)
	furniture("demo", ["House_Demo_041", "House_Demo", "House_Demo_042"], Vector3(-0.6, 0, -4.8), PI)

	# Comedor, con pasillo libre a la derecha.
	var table = furniture("demo", ["House_Demo_032"], Vector3(-2.8, 0, -2.0))
	furniture("demo", ["House_Demo_034"], Vector3(-2.8, table.end.y - 0.33, -2.0), 0.0, false)
	furniture("demo", ["House_Demo_033"], Vector3(-1.65, 0, -2.0))
	furniture("demo", ["House_Demo_035"], Vector3(-3.95, 0, -2.0))
	furniture("demo", ["Radio_02"], Vector3(-3.15, table.end.y + 0.05, -1.95), 0.3, false)
	light(Vector3(-2.8, 2.1, -2.4), 1.4, 6.0, Color(1.0, 0.82, 0.55))
	box("Lights", Vector3(-2.8, 2.55, -2.4), Vector3(0.3, 0.12, 0.3), glow(Color(1.0, 0.85, 0.6)))


func bedroom() -> void:
	boxes.bed = furniture("demo", ["bed_03"], Vector3(3.0, 0, -4.69))
	var night = furniture("demo", ["Chest_drawers_01"], Vector3(1.45, 0, -5.55))
	boxes.nightstand = night
	furniture("demo", ["Desk_lamp_01"], Vector3(1.25, night.end.y, -5.6), 0.0, false)
	furniture("demo", ["Alarm_clock"], Vector3(1.7, night.end.y, -5.45), 0.3, false)
	light(Vector3(1.45, night.end.y + 0.55, -5.3), 1.4, 5.5)
	furniture("demo", ["Chest_drawers"], Vector3(0.42, 0, -2.8), PI / 2)
	furniture("demo", ["Books"], Vector3(0.42, 0.89, -2.8), 0.6, false)
	furniture("demo", ["Chest_drawers_01_003"], Vector3(4.55, 0, -2.0), -PI / 2)
	furniture("demo", ["House_Demo_036"], Vector3(4.35, 0, -0.75), -2.4)
	panel("Furniture", Vector3(2.7, 0.006, -2.7), Vector2(1.8, 1.4), Vector3.UP, material(Color(0.3, 0.34, 0.5), "Fabric.jpg", Vector2(2, 1.5)))
	light(Vector3(2.6, 2.3, -2.2), 0.45, 5.5, Color(0.8, 0.78, 0.85))


# Inodoro y lavatorio son del pack Trailer Park; la bañera no existe: mallas
# simples de loza.
func bathroom() -> void:
	var white = material(Color(0.78, 0.8, 0.78))
	var dark = material(Color(0.25, 0.27, 0.28))
	furniture("props", ["Toilet"], Vector3(-7.25, 0, 1.15), PI)
	furniture("props", ["washbasin_01"], Vector3(-7.47, 0.45, 2.4), PI, false)
	cylinder(Vector3(-7.55, 0.23, 2.4), 0.09, 0.46, white)
	block("Sink", Vector3(-7.47, 0.5, 2.4), Vector3(0.51, 1.0, 0.64))
	# Espejo.
	box("Bathroom", Vector3(-7.72, 1.6, 2.4), Vector3(0.03, 0.72, 0.54), dark)
	box("Bathroom", Vector3(-7.7, 1.6, 2.4), Vector3(0.01, 0.62, 0.44), material(Color(0.5, 0.62, 0.68)))
	# Bañera: fondo y cuatro bordes.
	box("Bathroom", Vector3(-6.85, 0.08, 3.45), Vector3(1.75, 0.16, 0.74), white)
	for z in [3.11, 3.79]:
		box("Bathroom", Vector3(-6.85, 0.3, z), Vector3(1.75, 0.5, 0.08), white)
	for x in [-7.69, -6.01]:
		box("Bathroom", Vector3(x, 0.3, 3.45), Vector3(0.08, 0.5, 0.6), white)
	block("Bathtub", Vector3(-6.85, 0.28, 3.45), Vector3(1.75, 0.56, 0.76))
	light(Vector3(-6.3, 2.2, 2.2), 0.9, 4.0, Color(0.82, 0.9, 1.0))
	box("Lights", Vector3(-6.3, 2.62, 2.2), Vector3(0.28, 0.1, 0.28), glow(Color(0.85, 0.92, 1.0)))


func cylinder(at: Vector3, radius: float, height: float, mat: Material) -> void:
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	mesh.material = mat
	mesh_node("Bathroom", mesh, at)


# Sombra de contacto bajo un mueble apoyado en el piso.
func blob(area: AABB) -> void:
	var node = MeshInstance3D.new()
	node.name = "Blob"
	node.set_script(load("res://scripts/blob_shadow.gd"))
	node.size = Vector2(area.size.x, area.size.z) * 1.35
	node.strength = 0.65
	add(group("Shadows"), node)
	node.position = Vector3(area.get_center().x, 0.012, area.get_center().z)


# Altura de la superficie de un mueble bajo el punto (x, z), para apoyar cosas.
func top_at(node: MeshInstance3D, x: float, z: float, limit := 1.25) -> float:
	var faces = node.mesh.get_faces()
	var best := 0.0
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.segment_intersects_triangle(Vector3(x, limit, z), Vector3(x, 0, z),
			node.transform * faces[i], node.transform * faces[i + 1], node.transform * faces[i + 2])
		if hit != null:
			best = maxf(best, hit.y)
	return best


# Un objeto suelto, sin colisión.
func prop(mesh_name: String, at: Vector3, yaw := 0.0, s := 1.0) -> AABB:
	return furniture("props", [mesh_name], at, yaw, false, Vector3.ONE * s)


# Cuadro colgado: `normal` es hacia dónde mira.
func picture(mesh_name: String, at: Vector3, normal: Vector3, s := 1.8) -> void:
	# Los marcos del pack miran a -X de origen.
	prop(mesh_name, at, atan2(normal.x, normal.z) + PI / 2, s)


func cardboard(at: Vector3, size: float, yaw: float) -> void:
	var mesh = BoxMesh.new()
	mesh.size = Vector3(size, size * 0.8, size)
	mesh.material = material(Color(0.6, 0.45, 0.27), "Fabric.jpg", Vector2(3, 2))
	mesh_node("Decor", mesh, at + Vector3.UP * size * 0.4, yaw)
	var tape = material(Color(0.42, 0.33, 0.2))
	var strip = BoxMesh.new()
	strip.size = Vector3(size * 0.16, 0.006, size + 0.004)
	strip.material = tape
	mesh_node("Decor", strip, at + Vector3.UP * (size * 0.8 + 0.003), yaw)


func decorate() -> void:
	# ---- Living
	boxes.stand = furniture("props", ["Table_01"], Vector3(-1.5, 0, 4.8), 0.0, true, Vector3(1.0, 0.74, 0.8))
	boxes.tv = prop("TV", Vector3(-1.5, boxes.stand.end.y, 4.8), 0.0, TV_SCALE)
	furniture("props", ["Armchair"], Vector3(4.4, 0, 3.32))
	var library = furniture("props", ["Shelf"], Vector3(2.9, 0, 6.12), PI / 2)
	prop("Vase_01", Vector3(2.9, library.end.y, 6.12))
	var side = furniture("props", ["Table_02"], Vector3(-2.3, 0, 6.08))
	var lamp = prop("Lamp", Vector3(-2.3, side.end.y, 6.08), 0.0, 0.75)
	light(Vector3(-2.3, lamp.end.y - 0.15, 5.9), 0.8, 4.0)
	furniture("props", ["Plants_01"], Vector3(4.5, 0, 5.9))
	furniture("props", ["Plants"], Vector3(-4.4, 0, 0.6), 0.0, true, Vector3.ONE * 0.85)
	prop("Photo_frame", Vector3(4.55, 0.89, 2.62), -PI / 2)
	prop("Curtain", Vector3(-4.88, 0.25, 4.8), 0.0, 1.05)
	picture("Picture_frames", Vector3(-4.9, 1.6, 3.6), Vector3.RIGHT)
	picture("Picture_frames_001", Vector3(4.9, 1.55, 2.2), Vector3.LEFT)
	picture("Picture_frames_002", Vector3(3.2, 1.55, 0.09), Vector3.BACK)
	picture("Picture_frames_003", Vector3(1.55, 1.7, 6.41), Vector3.FORWARD, 2.2)
	prop("Clock", Vector3(0.0, 1.75, 0.11), PI / 2)
	panel("Furniture", Vector3(0, 0.007, 5.7), Vector2(1.1, 0.7), Vector3.UP, material(Color(0.28, 0.2, 0.14), "Fabric.jpg", Vector2(2, 1)))

	# ---- Cocina
	var counter: MeshInstance3D = group("Furniture").find_child("House_Demo_028", false, false)
	var stove: MeshInstance3D = group("Furniture").find_child("House_Demo_029", false, false)
	boxes.microwave = prop("Microwave", Vector3(-2.3, top_at(counter, -2.3, -5.62), -5.62), -PI / 2)
	prop("Coffee_maker", Vector3(-3.1, top_at(counter, -3.1, -5.65), -5.65))
	prop("Toaster", Vector3(-3.7, top_at(counter, -3.7, -5.65), -5.65))
	prop("Casserole", Vector3(-4.55, top_at(stove, -4.55, -4.1), -4.1))
	prop("Cereal", Vector3(-4.62, top_at(counter, -4.62, -5.0), -5.0), 0.3)
	prop("Cereal_01", Vector3(-4.6, top_at(counter, -4.6, -5.3), -5.3), -0.2)
	var table: MeshInstance3D = group("Furniture").find_child("House_Demo_034", false, false)
	prop("Dishes_01", Vector3(-2.5, top_at(table, -2.5, -2.15), -2.15))
	prop("Cup", Vector3(-2.95, top_at(table, -2.95, -1.75), -1.75), 0.8)
	prop("Banana", Vector3(-2.7, top_at(table, -2.7, -2.3), -2.3), 0.4)
	furniture("props", ["trash_can"], Vector3(-0.35, 0, -3.6))
	furniture("props", ["Plants_01"], Vector3(-4.5, 0, -0.55), 0.0, true, Vector3.ONE * 0.8)
	prop("Clock", Vector3(-0.11, 1.75, -2.0), 0.0)

	# ---- Dormitorio
	var wardrobe = furniture("props", ["Shelf"], Vector3(0.39, 0, -4.4))
	boxes.wardrobe = wardrobe
	prop("Vase", Vector3(0.39, wardrobe.end.y, -4.4))
	var small = furniture("props", ["Table_02"], Vector3(4.5, 0, -5.5))
	prop("Lamp_01", Vector3(4.5, small.end.y, -5.5), 0.0, 0.7)
	cardboard(Vector3(0.38, 0, -0.45), 0.44, 0.15)
	cardboard(Vector3(0.38, 0.352, -0.45), 0.34, -0.3)
	block("Boxes", Vector3(0.38, 0.32, -0.45), Vector3(0.46, 0.64, 0.46))
	prop("Curtain", Vector3(4.88, 0.25, -3.7), PI, 1.05)
	picture("Picture_frames", Vector3(3.0, 1.7, -5.9), Vector3.BACK, 2.6)
	picture("Picture_frames_005", Vector3(4.9, 1.55, -2.0), Vector3.LEFT)
	prop("Photo_frame_01", Vector3(4.55, 1.03, -1.8), -PI / 2)

	# ---- Baño
	prop("toilet_paper", Vector3(-7.55, 0, 0.73))
	prop("soap", Vector3(-7.45, 0.97, 2.64))
	prop("Champoo", Vector3(-7.4, 0.55, 3.79))
	prop("Champoo_01", Vector3(-7.15, 0.55, 3.79), 0.5)
	furniture("props", ["trash_can"], Vector3(-5.4, 0, 0.8), 0.0, true, Vector3.ONE * 0.7)
	# Toalla colgada y felpudo.
	box("Decor", Vector3(-6.2, 1.15, 0.6), Vector3(0.45, 0.65, 0.04), material(Color(0.62, 0.25, 0.22), "Fabric.jpg", Vector2(2, 2)))
	box("Decor", Vector3(-6.2, 1.5, 0.6), Vector3(0.6, 0.03, 0.05), material(Color(0.25, 0.27, 0.28)))
	panel("Furniture", Vector3(-6.5, 0.007, 2.85), Vector2(0.9, 0.55), Vector3.UP, material(Color(0.3, 0.45, 0.5), "Fabric.jpg", Vector2(2, 1)))


# Mesa ratona de tapa maciza, con patas y estante bajo.
func coffee_table(at: Vector3, size: Vector3) -> void:
	var wood = material(Color(0.5, 0.33, 0.2), "Wood_02.jpg", Vector2(2, 1))
	box("Furniture", at + Vector3.UP * (size.y - 0.025), Vector3(size.x, 0.05, size.z), wood)
	box("Furniture", at + Vector3.UP * 0.09, Vector3(size.x - 0.08, 0.025, size.z - 0.08), wood)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box("Furniture", at + Vector3(x * (size.x / 2.0 - 0.05), (size.y - 0.05) / 2.0, z * (size.z / 2.0 - 0.05)),
				Vector3(0.06, size.y - 0.05, 0.06), wood)
	block("CoffeeTable", at + Vector3.UP * size.y / 2.0, size)
	blob(AABB(at - Vector3(size.x / 2.0, 0, size.z / 2.0), size))


# Una carta sobre la mesa de la cocina, para leer sin llevársela.
func kitchen_note() -> void:
	var table: MeshInstance3D = group("Furniture").find_child("House_Demo_034", false, false)
	var at = Vector3(-2.5, top_at(table, -2.5, -1.75) + 0.004, -1.75)
	var paper = material(Color(0.85, 0.82, 0.7))
	box("Decor", at, Vector3(0.21, 0.004, 0.28), paper)
	for i in 5:
		box("Decor", at + Vector3(0, 0.003, -0.08 + i * 0.038), Vector3(0.15 - (i % 2) * 0.035, 0.002, 0.012), material(Color(0.18, 0.15, 0.14)))

	var area = Area3D.new()
	area.name = "KitchenNote"
	area.set_script(load("res://scripts/examinable_note.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.title = "Final Notice"
	area.text = "ALDO BONZI POWER COOPERATIVE\n\nYour account is two months overdue. Service will be cut off on Monday.\n\nScribbled below: \"Mum called again. She says she left the porch light on for you.\""
	add(group("Decor"), area)
	area.position = at + Vector3.UP * 0.08
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.45, 0.2, 0.45)
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(area, collision)


# Los puntos de la rutina y lo que se enciende con ellos (house_routine.gd).
func routine() -> void:
	var node = Node3D.new()
	node.name = "Routine"
	node.set_script(load("res://scripts/house_routine.gd"))
	add(scene, node)

	# Las zonas sobresalen de las colisiones para que el rayo las toque antes.
	spot(node, "Microwave", boxes.microwave.grow(0.14))
	spot(node, "Sofa", boxes.couch.grow(0.1), boxes.tv.merge(boxes.stand).grow(0.1))
	spot(node, "Bed", boxes.bed.grow(0.1))
	spot(node, "Nightstand", boxes.nightstand.grow(0.1))
	spot(node, "Wardrobe", boxes.wardrobe.grow(0.1))

	var oven = omni(node, "OvenLight", boxes.microwave.get_center() + Vector3(0, 0.05, 0.35), Color(1.0, 0.7, 0.3), 0.8, 1.6)
	oven.visible = false

	var tv: AABB = boxes.tv
	# El vidrio del televisor: corrido a la izquierda, donde no están las perillas.
	var quad = QuadMesh.new()
	quad.size = Vector2(0.455, 0.355) * TV_SCALE
	var static_screen = ShaderMaterial.new()
	static_screen.shader = load("res://shaders/tv_static.gdshader")
	quad.material = static_screen
	var screen = MeshInstance3D.new()
	screen.name = "TvScreen"
	screen.mesh = quad
	add(node, screen)
	screen.position = Vector3(tv.position.x - 0.004, tv.get_center().y, tv.get_center().z - 0.059 * TV_SCALE)
	screen.rotation.y = -PI / 2
	screen.visible = false
	var glare = omni(node, "TvLight", screen.position + Vector3(-0.35, 0.05, 0), Color(0.45, 0.62, 1.0), 1.1, 4.5)
	glare.visible = false

	# Sentado en el sillón, mirando la pantalla.
	var seat = Marker3D.new()
	seat.name = "Seat"
	add(node, seat)
	var eyes = Vector3(-4.2, 1.12, boxes.couch.get_center().z)
	seat.transform = Transform3D(Basis.looking_at(screen.position - eyes), eyes)
	var camera = Camera3D.new()
	camera.name = "SeatCamera"
	add(node, camera)

	wake_shot(node)
	# Donde queda de pie, ya en primera persona.
	marker(node, "WakeSpot", Vector3(1.75, 0.05, -3.8), Basis(Vector3.UP, 2.98))
	kitchen_window(node)
	debris(node)

# La cinemática del despertar: cámara fija en la esquina alta del dormitorio,
# picada hacia la cama, el cuerpo del protagonista y un relleno de luna.
func wake_shot(routine_node: Node) -> void:
	var camera = Camera3D.new()
	camera.name = "CornerCamera"
	camera.fov = 50.0
	camera.near = 0.08
	add(routine_node, camera)
	var at = Vector3(0.35, 2.5, -0.45)
	camera.transform = Transform3D(Basis.looking_at(Vector3(2.35, 0.8, -4.3) - at), at)

	var folder = "res://Assets/Characters_psx_1.2/Characters_psx_1.2/Characters_psx_02/"
	var actor = Node3D.new()
	actor.name = "WakeActor"
	actor.set_script(load("res://scripts/wake_actor.gd"))
	actor.skin_texture = load(folder + "Textures/Character_17_Police.png")
	add(routine_node, actor)
	var model = load(folder + "Models/Rig/Male/Character_17_Police.fbx").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	# La cadera del modelo está a 1,07 m: queda en el origen del nodo.
	model.position = Vector3(0, -1.07, 0)
	add(actor, model)

	var moon = omni(routine_node, "WakeLight", Vector3(1.6, 2.3, -3.0), Color(0.5, 0.62, 0.95), 0.8, 4.5)
	moon.visible = false


func marker(parent: Node, marker_name: String, at: Vector3, basis: Basis) -> void:
	var node = Marker3D.new()
	node.name = marker_name
	add(parent, node)
	node.transform = Transform3D(basis, at)


func piece(parent: Node, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	mesh.surface_set_material(0, mat) if mesh is ArrayMesh else mesh.set("material", mat)
	var node = MeshInstance3D.new()
	node.mesh = mesh
	add(parent, node)
	node.position = at
	return node


func slab(parent: Node, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size
	piece(parent, mesh, at, mat)


# Triángulo plano sobre la pared o el piso.
func sliver(parent: Node, points: Array, mat: Material) -> void:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in points:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(p - points[0])
	var mesh = tool.commit()
	piece(parent, mesh, points[0], mat)


# Ventana de la pared izquierda de la cocina: entera o hecha añicos.
func kitchen_window(routine_node: Node) -> void:
	var at = Vector3(-4.915, 1.55, -1.85)
	var wood = material(Color(0.36, 0.25, 0.17), "Wood.jpg")
	var frame = Node3D.new()
	frame.name = "WindowFrame"
	add(routine_node, frame)
	for y in [-0.55, 0.55]:
		slab(frame, at + Vector3(0.02, y, 0), Vector3(0.07, 0.09, 1.29), wood)
	for z in [-0.6, 0.6]:
		slab(frame, at + Vector3(0.02, 0, z), Vector3(0.07, 1.1, 0.09), wood)

	var intact = Node3D.new()
	intact.name = "WindowIntact"
	add(routine_node, intact)
	intact.position = at
	slab(intact, Vector3.ZERO, Vector3(0.008, 1.05, 1.15), glow(Color(0.06, 0.1, 0.19)))
	slab(intact, Vector3(0.012, 0, 0), Vector3(0.02, 1.05, 0.045), wood)
	slab(intact, Vector3(0.012, 0, 0), Vector3(0.02, 0.045, 1.15), wood)

	var broken = Node3D.new()
	broken.name = "WindowBroken"
	add(routine_node, broken)
	broken.position = at
	slab(broken, Vector3.ZERO, Vector3(0.008, 1.05, 1.15), glow(Color(0.004, 0.006, 0.012)))
	slab(broken, Vector3(0.012, 0.3, 0), Vector3(0.02, 0.45, 0.045), wood)
	# Puntas de vidrio que quedaron en el marco.
	var shard = glow(Color(0.42, 0.55, 0.66))
	shard.cull_mode = BaseMaterial3D.CULL_DISABLED
	for points in [[[-0.53, 0.57], [-0.2, 0.57], [-0.48, 0.2]], [[-0.02, 0.57], [0.3, 0.57], [0.1, 0.33]],
			[[0.53, 0.57], [0.53, 0.1], [0.34, 0.38]], [[0.53, -0.53], [0.53, -0.12], [0.22, -0.45]],
			[[0.12, -0.53], [-0.22, -0.53], [-0.08, -0.22]], [[-0.53, -0.53], [-0.53, -0.05], [-0.33, -0.34]]]:
		sliver(broken, points.map(func(p): return Vector3(0.022, p[1] * 0.95, p[0])), shard)
	broken.visible = false


# Vidrios, la piedra y la nota en el piso de la cocina.
func debris(routine_node: Node) -> void:
	var node = Node3D.new()
	node.name = "Debris"
	add(routine_node, node)
	var random = RandomNumberGenerator.new()
	random.seed = 330
	var shine = glow(Color(0.62, 0.78, 0.9))
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 38:
		# Más juntos bajo la ventana, desparramados hacia la piedra.
		var far = random.randf() * random.randf()
		var center = Vector3(-4.75 + far * 1.5, 0.008, -1.85 + random.randf_range(-0.6, 0.6) + far * 0.9)
		var points = []
		for k in 3:
			var a = TAU * k / 3.0 + random.randf_range(-0.5, 0.5)
			points.append(center + Vector3(cos(a), 0, sin(a)) * random.randf_range(0.015, 0.07))
		sliver(node, points, shine)

	# Piedra irregular: una esfera de pocas caras con los vértices corridos.
	var sphere = SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.17
	sphere.radial_segments = 7
	sphere.rings = 3
	var arrays = sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var v = vertices[i]
		# Los vértices repetidos en la costura se mueven igual.
		var bump = 1.0 + 0.28 * sin(v.x * 71.0 + v.y * 37.0) * cos(v.z * 53.0 - v.y * 29.0)
		vertices[i] = v * bump
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var rock = ArrayMesh.new()
	rock.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	piece(node, rock, Vector3(-3.45, 0.085, -0.85), material(Color(0.72, 0.68, 0.62), "Concrete.jpg", Vector2(2, 1)))

	var paper = material(Color(0.86, 0.83, 0.72))
	slab(node, Vector3(-3.08, 0.012, -0.9), Vector3(0.2, 0.014, 0.26), paper)
	slab(node, Vector3(-3.05, 0.024, -0.93), Vector3(0.11, 0.012, 0.14), paper)

	# Pisar los vidrios suena: una losa que solo ve el rayo de los pasos, activa
	# cuando la ventana ya está rota (house_routine.gd).
	var glass = StaticBody3D.new()
	glass.name = "GlassFloor"
	glass.collision_layer = 0
	glass.collision_mask = 0
	glass.set_meta("surface", "glass")
	add(routine_node, glass)
	glass.position = Vector3(-3.9, 0.01, -1.45)
	var patch = BoxShape3D.new()
	patch.size = Vector3(2.0, 0.02, 2.5)
	var patch_shape = CollisionShape3D.new()
	patch_shape.shape = patch
	add(glass, patch_shape)

	var area = Area3D.new()
	area.name = "ThreatNote"
	area.set_script(load("res://scripts/examinable_note.gd"))
	area.collision_layer = 0
	area.collision_mask = 0
	# Sin encabezado: la hoja habla sola.
	area.title = ""
	area.text = "\"We know who you are, Officer.\nStop digging into the case... or next time it won't be a rock.\""
	area.glint = true
	add(routine_node, area)
	area.position = Vector3(-3.08, 0.04, -0.9)
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.6, 0.35, 0.6)
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(area, collision)
	collision.position.y = 0.12
	node.visible = false


func spot(parent: Node, spot_name: String, first: AABB, second := AABB()) -> void:
	var area = Area3D.new()
	area.name = spot_name
	area.set_script(load("res://scripts/story_spot.gd"))
	area.collision_layer = 0
	area.collision_mask = 0
	add(parent, area)
	for zone in [first, second]:
		if zone.size == Vector3.ZERO:
			continue
		var shape = BoxShape3D.new()
		shape.size = zone.size
		var collision = CollisionShape3D.new()
		collision.shape = shape
		add(area, collision)
		collision.position = zone.get_center()


func omni(parent: Node, light_name: String, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp = OmniLight3D.new()
	lamp.name = light_name
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	add(parent, lamp)
	lamp.position = at
	return lamp


# Puntos despejados de cada habitación para el botón UNSTUCK: primero el centro y
# después alternativas, por si ahí hay un mueble (player.gd descarta los ocupados).
func safe_spots() -> void:
	for room in [Rect2(-5, 0, 10, 6.5), Rect2(-5, -6, 5, 6), Rect2(0, -6, 5, 6), Rect2(-7.8, 0.5, 2.8, 3.4)]:
		var center: Vector2 = room.get_center()
		for offset in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
				Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(2, 0), Vector2(-2, 0)]:
			var at: Vector2 = center + offset * 0.7
			if not room.grow(-0.45).has_point(at):
				continue
			var spot = Marker3D.new()
			spot.name = "SafeSpot"
			spot.add_to_group("safe_spots", true)
			spot.set_meta("room", room)
			add(group("SafeSpots"), spot)
			spot.position = Vector3(at.x, 0, at.y)


func exit_door() -> void:
	furniture("demo", ["House_Demo_039"], Vector3(0, 0, 6.4), 0.0, false)
	furniture("demo", ["House_Demo_004"], Vector3(0, 0, 6.38), 0.0, false)

	var area = Area3D.new()
	area.name = "ExitDoor"
	area.set_script(load("res://scripts/door.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.prompt = "[E] Go outside"
	area.target_scene = "res://scenes/night_street.tscn"
	area.spawn = NodePath("HomeSpawn")
	add(group("Doors"), area)
	area.position = Vector3(0, 1.1, 6.25)
	var shape = BoxShape3D.new()
	shape.size = Vector3(1.1, 2.2, 0.3)
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(area, collision)

func environment() -> void:
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.42)
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var world = WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add(scene, world)

	var ambience = Node.new()
	ambience.name = "Ambience"
	ambience.set_script(load("res://scripts/ambient_audio.gd"))
	# Adentro no llegan los grillos: heladera y reloj.
	ambience.night_stream = load(SOUNDS + "house_ambient_loop.wav")
	ambience.night_volume_db = -8.0
	add(scene, ambience)
