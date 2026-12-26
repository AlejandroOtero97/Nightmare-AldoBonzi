extends SceneTree
## Regenera scenes/night_street.tscn. SOBRESCRIBE la escena: los cambios hechos
## a mano en el editor se pierden.
##   godot --path . --script res://tools/build_night_street.gd

const URBAN = "res://Assets/URBAN/URBAN/"
const CARS = "res://Assets/PSX_Style_Cars_by_GGBot_(August2023)/"
const TREES = "res://Assets/tree_pack_1.1/tree_pack_1.1/"
const NEW = "res://Assets/Assets nuevos/"
const FURNITURE = NEW + "Street Furniture/"
const TRAILER = NEW + "Trailer_Park/Trailer_Park/"
const SOUNDS = "res://Assets/Sounds/"
# Metros de calle que siguen tras cada extremo (no transitables): por ahí entra
# y sale el colectivo, ya perdido en la niebla.
const BEYOND = 48.0
# Altura mínima de las copas.
const CLEARANCE = 2.3
# Mallas sueltas sacadas de los muestrarios FBX.
const EXTRACTED = "res://models/extracted/"

const ROAD_Y = 0.16
const WALK_Y = 0.32
const FRONT = 11.0      # Línea de fachada (|x|).
const BACK = 20.0       # Fondo de plazas y baldíos (|x|).
const HALF = 72.0       # La calle va de z = -HALF a +HALF.
# Capas del suelo sobre la vereda base (WALK_Y): separadas para que no parpadeen.
const GRASS_Y = 0.012
const SLAB_Y = 0.024
# Capa de física de lo que solo está para el sonido de los pasos: la toca el
# GroundRay del jugador, pero no su cuerpo (no hay bordes en los que engancharse).
const UNDERFOOT_LAYER = 4
# La casa del jugador va retirada: entre la reja y la fachada queda un jardincito.
const HOME_SETBACK = 1.3
# Centro de la rotonda (x, z), tras el extremo -z.
const CIRCLE = Vector2(0.0, -89.0)

# Parcelas de cada vereda, de +z a -z: [tipo, largo]. Cada lado suma 2 * HALF.
const LEFT = [["house", 9], ["house", 9], ["block", 12], ["park", 18], ["house", 9], ["house", 9],
	["block", 12], ["vacant", 12], ["house", 9], ["house", 9], ["block", 12], ["lot_closed", 24]]
const RIGHT = [["block", 12], ["house", 9], ["house", 9], ["plaza_open", 12], ["house", 9], ["block", 12],
	["plaza_lit", 18], ["house", 9], ["block", 12], ["house", 9], ["house", 9], ["block", 12], ["house", 12]]

const STREET_TREES = ["tree19", "tree22", "tree24", "tree15", "tree23"]
const PARK_TREES = ["tree17", "tree20", "tree26", "tree03", "tree35"]
const BUSHES = ["bush02", "bush04", "bush06", "bush08"]
# Revoques claros y gastados, ocres y algún color apagado.
const HOUSE_COLORS = [Color(0.78, 0.74, 0.64), Color(0.7, 0.55, 0.34), Color(0.72, 0.7, 0.68),
	Color(0.55, 0.38, 0.36), Color(0.45, 0.52, 0.56), Color(0.62, 0.64, 0.5)]
# Matices del follaje: verdes apagados, oscuros y algunos otoñales.
const TINTS = [Color(1, 1, 1), Color(0.7, 0.8, 0.66), Color(0.55, 0.68, 0.55), Color(0.85, 0.86, 0.7),
	Color(1.0, 0.86, 0.55), Color(0.92, 0.72, 0.5), Color(0.68, 0.76, 0.74)]
# Entradas de auto [vereda, z, auto estacionado encima ("" = libre)].
const DRIVEWAYS = [[1.0, 49.5, "Car 03/Car3"], [1.0, 25.5, "Car 01/Car"], [1.0, -10.5, ""],
	[1.0, -46.5, "Car 07/Car7"], [-1.0, 10.5, "Car 02/Car2"], [-1.0, -25.5, "Car 01/Car"], [-1.0, -34.5, ""]]
# z del poste con el aviso de la línea 56 (vereda del jugador).
const NOTICE_Z = 30.0
# Rotonda: calzada, isleta, frente de las casas y radio por el que gira el colectivo.
const ROAD_RADIUS = 12.2
const ISLAND_RADIUS = 4.6
const RING_RADIUS = 18.5
const BUS_RADIUS = 8.4
# Farolas [vereda, z], a mitad de camino entre dos árboles.
const LAMPS = [[-1.0, 62], [1.0, 46], [-1.0, 30], [1.0, 14], [1.0, -2], [-1.0, -18], [1.0, -34], [-1.0, -50], [1.0, -66]]

var scene: Node3D
var groups := {}
var materials := {}
var extracted := {}
# Parcelas ya construidas, para levantar después las medianeras.
var built_lots := []
var rng := RandomNumberGenerator.new()
var house_count := 0
# Huecos de la franja de césped, donde la cruzan senderos y cocheras: [vereda, z0, z1].
var verge_cuts := []


func _init():
	rng.seed = 7
	scene = Node3D.new()
	scene.name = "NightStreet"
	root.add_child(scene)

	street()
	lots(-1.0, LEFT)
	lots(1.0, RIGHT)
	street_trees()
	street_furniture()
	utility_poles()
	sidewalk_clutter()
	beyond_ends()
	party_walls()
	bus()
	driveways()
	verge()
	items()
	warning_notice()
	sidewalk_barrier()
	ambience()
	ends()
	ground_collisions()
	roundabout()
	characters()
	environment()
	safe_spots()

	var player = load("res://scenes/player.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	add(scene, player)
	# En la vereda de casa (la derecha), mirando hacia ella (-Z).
	var spawn = Marker3D.new()
	spawn.name = "SpawnPoint"
	add(scene, spawn)
	spawn.position = Vector3(8.9, WALK_Y + 0.05, 60)
	player.position = spawn.position

	var psx = Node.new()
	psx.name = "PsxMaterials"
	psx.set_script(load("res://scripts/psx_materials.gd"))
	psx.floor_height = WALK_Y
	# El temblor de vértices en el suelo hace pelear las capas entre sí.
	psx.ground_snap = false
	add(scene, psx)

	var packed = PackedScene.new()
	packed.pack(scene)
	var error = ResourceSaver.save(packed, "res://scenes/night_street.tscn")
	write_uids("res://scenes/night_street.tscn")
	print("night_street.tscn: ", error_string(error))
	quit()


# ---------------------------------------------------------------- utilidades

# Guardada desde un script, la escena solo lleva rutas: se añaden los UID.
func write_uids(path: String) -> void:
	var lines = FileAccess.get_file_as_string(path).split("\n")
	for i in lines.size():
		if not lines[i].begins_with("[ext_resource") or lines[i].contains(" uid="):
			continue
		var id = ResourceLoader.get_resource_uid(lines[i].get_slice('path="', 1).get_slice('"', 0))
		if id != ResourceUID.INVALID_ID:
			lines[i] = lines[i].replace(" path=", ' uid="%s" path=' % ResourceUID.id_to_text(id))
	FileAccess.open(path, FileAccess.WRITE).store_string("\n".join(lines))


func add(parent: Node, node: Node) -> Node:
	parent.add_child(node, true)
	node.owner = scene
	return node


func group(name: String) -> Node3D:
	if not groups.has(name):
		var n = Node3D.new()
		n.name = name
		groups[name] = add(scene, n)
	return groups[name]


# Caja que ocupa un modelo, en el espacio de su raíz.
func bounds(node: Node3D) -> AABB:
	if node is MeshInstance3D:
		return node.mesh.get_aabb()
	var box := AABB()
	var first = true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = m.transform
		var q = m.get_parent()
		while q != node:
			t = q.transform * t
			q = q.get_parent()
		var b = t * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# Coloca un modelo con el centro de su base en `at` (muchos GLB traen desplazamientos).
func place(group_name: String, path: String, at: Vector3, yaw := 0.0, s := Vector3.ONE) -> Node3D:
	var res = load(path)
	var node: Node3D
	if res is Mesh:
		node = MeshInstance3D.new()
		node.mesh = res
	else:
		node = res.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var box = node.transform * bounds(node)
	node.name = path.get_file().get_basename()
	var pivot = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var basis = Basis(Vector3.UP, yaw) * Basis.from_scale(s)
	node.transform = Transform3D(basis, at - basis * pivot) * node.transform
	add(group(group_name), node)
	return node


func material(key: String, color: Color, texture: Texture2D = null, tiles := Vector2.ONE) -> StandardMaterial3D:
	if not materials.has(key):
		var m = StandardMaterial3D.new()
		m.albedo_color = color
		m.albedo_texture = texture
		m.uv1_scale = Vector3(tiles.x, tiles.y, 1)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		materials[key] = m
	return materials[key]


func mesh_node(group_name: String, name: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	add(group(group_name), node)
	node.position = at
	return node


func block_mesh(group_name: String, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	mesh_node(group_name, "Box", mesh, at)


# Suelo plano subdividido (así el mapeo afín no lo deforma demasiado).
func floor_patch(center: Vector3, size: Vector2, texture_path: String) -> void:
	var mesh = PlaneMesh.new()
	mesh.size = size
	mesh.subdivide_width = maxi(int(size.x) - 1, 0)
	mesh.subdivide_depth = maxi(int(size.y) - 1, 0)
	mesh.material = material("%s %s" % [texture_path, size], Color.WHITE, load(texture_path), size / 2.0)
	mesh_node("Ground", "Patch", mesh, center)
	# Losa fina encima de la vereda: el rayo de los pasos la encuentra primero.
	underfoot(body(center + Vector3.DOWN * 0.008, Vector3(size.x, 0.02, size.y)), "grass")


func collider(shape: Shape3D, at: Vector3, yaw := 0.0) -> StaticBody3D:
	var collision = CollisionShape3D.new()
	collision.shape = shape
	var b = StaticBody3D.new()
	b.name = "Body"
	add(group("Collisions"), b)
	b.position = at
	b.rotation.y = yaw
	add(b, collision)
	return b


func body(at: Vector3, size: Vector3, yaw := 0.0) -> StaticBody3D:
	var shape = BoxShape3D.new()
	shape.size = size
	return collider(shape, at, yaw)


# Superficie para el sonido de los pasos: "stone" (por defecto), "grass" o "metal".
func surface(b: StaticBody3D, kind: String) -> void:
	b.set_meta("surface", kind)


# Como surface(), para losas al ras del suelo: no frenan al jugador.
func underfoot(b: StaticBody3D, kind: String) -> void:
	surface(b, kind)
	b.collision_layer = UNDERFOOT_LAYER
	b.collision_mask = 0


func post(at: Vector3, radius: float, height := 3.0) -> void:
	var shape = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider(shape, at + Vector3.UP * height / 2)


# Modelo con una caja de colisión de su tamaño.
func solid(group_name: String, path: String, at: Vector3, yaw := 0.0, s := 1.0) -> StaticBody3D:
	var node = place(group_name, path, at, yaw, Vector3.ONE * s)
	var size = bounds(node).size * s
	return body(at + Vector3.UP * size.y / 2, size, yaw)


func plant(name: String, at: Vector3, s: float, radius: float, clearance := 0.0) -> void:
	var size = Vector3.ONE * s
	# Los árboles no salen clonados: más anchos o más altos, y de copa distinta.
	if clearance > 0.0:
		var wide = rng.randf_range(0.85, 1.18)
		size = Vector3(wide, rng.randf_range(0.85, 1.2), wide) * s
		clearance += rng.randf_range(0.0, 0.55)
	var node = place("Vegetation", TREES + "models/%s.fbx" % name, at, rng.randf() * TAU, size)
	node.set_script(load("res://scripts/foliage.gd"))
	node.texture = load(TREES + "textures/%s.png" % name)
	node.tint = pick(TINTS)
	# Árboles: copa por encima de la cámara.
	node.clearance = clearance
	post(at, radius)
	if clearance > 0.0:
		blob(at + Vector3.UP * 0.035, Vector2(2.0, 2.0), 0.55)


func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]


# Saca una malla de un muestrario FBX a su propio .res (con su material).
func extract(mesh_name: String) -> Dictionary:
	if extracted.has(mesh_name):
		return extracted[mesh_name]
	var source = "Trailer_Park.fbx" if mesh_name.begins_with("Electric") else "Trailer_Park_Props.fbx"
	var model: Node = load(TRAILER + "Models/" + source).instantiate()
	var found: MeshInstance3D = model.find_child(mesh_name, true, false)
	var basis: Basis = found.transform.basis
	var parent = found.get_parent()
	while parent != model:
		basis = parent.transform.basis * basis
		parent = parent.get_parent()
	var mesh: Mesh = found.mesh.duplicate()
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, found.get_active_material(i))
	DirAccess.make_dir_recursive_absolute(EXTRACTED)
	var path = EXTRACTED + mesh_name.validate_filename().replace(" ", "_") + ".res"
	ResourceSaver.save(mesh, path)
	mesh.take_over_path(path)
	model.free()
	extracted[mesh_name] = {"mesh": mesh, "basis": basis}
	return extracted[mesh_name]


# Como place(), para una pieza extraída.
func prop_mesh(group_name: String, mesh_name: String, at: Vector3, yaw := 0.0, s := 1.0) -> AABB:
	var piece = extract(mesh_name)
	var node = MeshInstance3D.new()
	node.name = mesh_name.validate_node_name()
	node.mesh = piece.mesh
	var box: AABB = Transform3D(piece.basis) * piece.mesh.get_aabb()
	var pivot = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var turn = Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s)
	node.transform = Transform3D(turn * piece.basis, at - turn * pivot)
	add(group(group_name), node)
	return AABB(at - Vector3(box.size.x, 0, box.size.z) * s / 2.0, box.size * s)


func prop_solid(mesh_name: String, at: Vector3, yaw := 0.0, kind := "stone") -> void:
	var size = prop_mesh("Props", mesh_name, at, yaw).size
	surface(body(at + Vector3.UP * size.y / 2, size, yaw), kind)


# Modelos de "Street Furniture": vienen sin textura y a escala grande.
func furniture(model: String, at: Vector3, yaw: float, s: float, solid_body := false, kind := "stone") -> void:
	var texture = "barrel" if model == "Barrel" else model
	var node = place("Props", FURNITURE + "%s/%s.fbx" % [model, model], at, yaw, Vector3.ONE * s)
	node.set_script(load("res://scripts/foliage.gd"))
	node.texture = load(FURNITURE + "%s/%s.png" % [model, texture])
	if solid_body:
		var size = bounds(node).size * s
		surface(body(at + Vector3.UP * size.y / 2, size, yaw), kind)


# Chapa tirada en el suelo: se puede caminar encima y suena a metal.
func metal_sheet(at: Vector3, size: Vector2, yaw: float) -> void:
	var mesh = BoxMesh.new()
	mesh.size = Vector3(size.x, 0.03, size.y)
	mesh.material = material("sheet", Color(0.7, 0.7, 0.72), load(TRAILER + "Textures/MetalPlates.jpg"), Vector2(3, 2))
	var node = mesh_node("Ground", "Sheet", mesh, at + Vector3.UP * (SLAB_Y - 0.015))
	node.rotation.y = yaw
	underfoot(body(at + Vector3.UP * (SLAB_Y - 0.015), mesh.size, yaw), "metal")


# ---------------------------------------------------------------- escenario

func street() -> void:
	for i in int(HALF * 2 / 16):
		var z = -HALF + 8 + i * 16
		place("Road", URBAN + "Roads/Road type 1/road_1_straight.glb", Vector3(0, 0, z))
		for x in [-9.5, 9.5]:
			place("Road", URBAN + "Roads/Road sides/road_side_full.glb", Vector3(x, 0, z))


# La franja de césped entre el cordón y la vereda de cemento, cortada donde la
# cruzan senderos y cocheras (así no quedan dos suelos superpuestos).
func verge() -> void:
	for side in [-1.0, 1.0]:
		var cuts = verge_cuts.filter(func(c): return c[0] == side)
		cuts.sort_custom(func(a, b): return a[1] < b[1])
		cuts.append([side, HALF, HALF])
		var from := -HALF
		for cut in cuts:
			# Tramos de 8 m como mucho.
			var run: float = cut[1] - from
			var parts := int(ceil(run / 8.0))
			for i in parts:
				var length := run / parts
				floor_patch(Vector3(side * 6.8, WALK_Y + GRASS_Y, from + length * (i + 0.5)),
					Vector2(2.3, length), "res://Assets/grass_psx.png")
			from = maxf(from, cut[2])


func lots(side: float, list: Array) -> void:
	var z = HALF
	var index = 0 if side < 0 else 2
	for lot in list:
		var length: float = lot[1]
		var center = z - length / 2.0
		var info = {"side": side, "z": center, "length": length, "type": lot[0], "height": 0.0, "depth": BACK + 0.5}
		match lot[0]:
			"house": info.height = house(side, center, length, index)
			"block":
				var size: Vector2 = block(side, center, length, index)
				info.height = size.x
				info.depth = maxf(info.depth, size.y)
			"park": park(side, center, length)
			"vacant": vacant(side, center, length)
			"plaza_open": plaza_open(side, center, length)
			"plaza_lit": plaza_lit(side, center, length)
			"lot_closed": lot_closed(side, center, length)
		built_lots.append(info)
		z -= length
		index += 1


# Casa de barrio de una o dos plantas: revoque o ladrillo, techo de tejas o
# azotea con cornisa, a veces reja baja al frente y portón de cochera.
func house(side: float, z: float, length: float, index: int) -> float:
	var modules = int(length / 3.0)
	var start = z - length / 2.0
	# La casa del jugador: la última de la derecha, al fondo de la calle.
	var home = side > 0 and start <= -HALF + 0.1
	var style = "stuco" if home else ["stuco", "brick", "fancy_brick", "stuco"][house_count % 4]
	var floors = 2 if house_count % 2 == 1 and not home else 1
	var tiled = home or floors == 2 or house_count % 3 == 0
	var fenced = not home and house_count % 3 != 2
	# Línea de fachada de esta casa (|x|).
	var front = FRONT + (HOME_SETBACK if home else 0.0)
	house_count += 1

	var garage = -1
	for d in DRIVEWAYS:
		if d[0] == side and absf(d[1] - z) < length / 2.0:
			garage = int((d[1] - start) / 3.0)
	var door = rng.randi() % modules
	if home:
		door = 2
	elif door == garage:
		door = (garage + 1) % modules

	for storey in floors:
		for i in modules:
			var piece = style + "_wall_window_%d" % (1 + index % 2)
			if storey == 0 and i == door:
				piece = style + ("_wall_old_door_indent" if home or index % 2 else "_wall_metal_door_indent")
			var at = Vector3(side * front, WALK_Y + storey * 3.0, start + 1.5 + i * 3.0)
			place("Houses", URBAN + "Building Parts/%s.glb" % piece, at)

	var height = floors * 3.0
	var paint = house_paint(style)
	block_mesh("Houses", Vector3(side * (front + 3.15), WALK_Y + height / 2, z), Vector3(6, height, length - 0.05), paint)
	if tiled:
		gable_roof(Vector3(side * front, WALK_Y + height, z), Vector3(side, 0, 0), Vector3(0, 0, 1), length, paint)
	else:
		block_mesh("Houses", Vector3(side * front, WALK_Y + height + 0.2, z), Vector3(0.45, 0.4, length), paint)
	body(Vector3(side * (front + 4.75), 2.5, z), Vector3(9.5, 5, length))
	facade_details(side, front, z, length, height, door, not tiled, home)

	for i in modules:
		var module_z = start + 1.5 + i * 3.0
		if i == garage:
			garage_gate(side, module_z)
		elif i != door and fenced:
			front_fence(side, module_z)
	# El caminito de la puerta al cordón, a través del césped.
	if not home:
		path_slab(side, start + 1.5 + door * 3.0, 1.1, "paving", Color(0.62, 0.6, 0.55))
	else:
		var door_z = start + 1.5 + door * 3.0
		home_entrance(Vector3(side * front, WALK_Y, door_z), side)
		home_front(side, z, length, door_z)
		# La ventana iluminada: la segunda contando desde la puerta.
		home_window(Vector3(side * front, WALK_Y, door_z - 3.0), side)
	return height + 0.4


# Pintura del cuerpo según la fachada.
func house_paint(style: String) -> StandardMaterial3D:
	if style != "stuco":
		return material("body_brick", Color(0.92, 0.78, 0.7), load(URBAN + "textures/brick_wall.jpg"), Vector2(9, 6))
	var i = rng.randi() % HOUSE_COLORS.size()
	return material("body_stucco%d" % i, HOUSE_COLORS[i], load(URBAN + "textures/sctucco.jpg"), Vector2(6, 4))


# Hileras de tejas en píxeles.
func tile_material() -> StandardMaterial3D:
	if not materials.has("tiles"):
		var noise = RandomNumberGenerator.new()
		noise.seed = 1578
		var image = Image.create(16, 16, false, Image.FORMAT_RGB8)
		for y in 16:
			for x in 16:
				var color = Color(0.55, 0.22, 0.13).darkened(noise.randf_range(0.0, 0.22))
				if y % 4 == 3 or (x + (y / 4) * 2) % 4 == 0:
					color = color.darkened(0.45)
				image.set_pixel(x, y, color)
		var mat = material("tiles", Color.WHITE, ImageTexture.create_from_image(image))
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return materials["tiles"]


# Techo a dos aguas con la cumbrera paralela al frente. `front` es el centro de la
# fachada a la altura del alero; `inward`, hacia el fondo.
func gable_roof(front: Vector3, inward: Vector3, along: Vector3, width: float, paint: StandardMaterial3D) -> void:
	var eave_front = front - inward * 0.45 + Vector3.DOWN * 0.08
	var ridge = front + inward * 3.15 + Vector3.UP * 1.5
	var eave_back = front + inward * 6.45 + Vector3.DOWN * 0.08
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts = int(ceil(width / 1.5))
	for i in parts:
		var a = along * (-width / 2.0 + width * i / parts)
		var b = along * (-width / 2.0 + width * (i + 1) / parts)
		for slope in [[eave_front, ridge], [eave_back, ridge]]:
			var v = slope[0].distance_to(slope[1]) / 1.2
			var u = Vector2(i, i + 1) * width / parts / 1.2
			var normal: Vector3 = along.cross(slope[1] - slope[0]).normalized()
			if normal.y < 0.0:
				normal = -normal
			for corner in [[slope[0] + a, Vector2(u.x, v)], [slope[0] + b, Vector2(u.y, v)], [slope[1] + b, Vector2(u.y, 0)],
					[slope[0] + a, Vector2(u.x, v)], [slope[1] + b, Vector2(u.y, 0)], [slope[1] + a, Vector2(u.x, 0)]]:
				tool.set_normal(normal)
				tool.set_uv(corner[1])
				tool.add_vertex(corner[0])
	var roof = tool.commit()
	roof.surface_set_material(0, tile_material())
	mesh_node("Houses", "Roof", roof, Vector3.ZERO)

	# Los hastiales, del color de la casa.
	var sides = SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for end in [-1.0, 1.0]:
		var at = along * end * (width / 2.0 - 0.03)
		for p in [[front + inward * 0.15 + at, Vector2(0, 1)], [front + inward * 6.15 + at, Vector2(1, 1)], [ridge + at, Vector2(0.5, 0.6)]]:
			sides.set_normal(along * end)
			sides.set_uv(p[1])
			sides.add_vertex(p[0])
	var both = paint.duplicate()
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gables = sides.commit()
	gables.surface_set_material(0, both)
	mesh_node("Houses", "Gable", gables, Vector3.ZERO)


# Varias cajas del mismo material en una sola malla (rejas y portones).
func boxes(group_name: String, name: String, parts: Array, mat: Material) -> void:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var box = BoxMesh.new()
		box.size = part[1]
		tool.append_from(box, 0, Transform3D(Basis(), part[0]))
	var mesh = tool.commit()
	mesh.surface_set_material(0, mat)
	mesh_node(group_name, name, mesh, Vector3.ZERO)


# Murete de ladrillo con pilares y reja negra baja, delante de un módulo.
func front_fence(side: float, z: float) -> void:
	var x = side * (FRONT - 0.75)
	var brick = material("fence_brick", Color(0.85, 0.66, 0.56), load(URBAN + "textures/brick_wall.jpg"), Vector2(3, 1))
	var iron = material("fence_iron", Color(0.07, 0.075, 0.08))
	var walls = [[Vector3(x, WALK_Y + 0.23, z), Vector3(0.22, 0.46, 2.8)]]
	for end in [-1.4, 1.4]:
		walls.append([Vector3(x, WALK_Y + 0.7, z + end), Vector3(0.32, 1.4, 0.22)])
	var bars = [[Vector3(x, WALK_Y + 1.14, z), Vector3(0.05, 0.05, 2.6)]]
	for i in 11:
		bars.append([Vector3(x, WALK_Y + 0.84, z - 1.2 + i * 0.24), Vector3(0.035, 0.76, 0.035)])
	boxes("Houses", "FenceWall", walls, brick)
	boxes("Houses", "FenceBars", bars, iron)
	body(Vector3(x, WALK_Y + 0.7, z), Vector3(0.3, 1.4, 3.0))


# Portón de cochera sobre la línea de fachada.
func garage_gate(side: float, z: float) -> void:
	var x = side * (FRONT - 0.14)
	var panel = material("gate_panel", Color(0.2, 0.17, 0.14))
	var iron = material("fence_iron", Color(0.07, 0.075, 0.08))
	block_mesh("Houses", Vector3(x, WALK_Y + 1.15, z), Vector3(0.08, 2.3, 2.7), panel)
	var ribs = [[Vector3(x - side * 0.06, WALK_Y + 2.34, z), Vector3(0.12, 0.12, 2.85)]]
	for i in 12:
		ribs.append([Vector3(x - side * 0.055, WALK_Y + 1.15, z - 1.27 + i * 0.231), Vector3(0.03, 2.3, 0.05)])
	boxes("Houses", "GateBars", ribs, iron)


# Losa a través del césped, desde el cordón hasta la fachada.
func path_slab(side: float, z: float, width: float, key: String, color: Color, to_x := 10.995) -> void:
	var mat = material(key, color, load(URBAN + "textures/metal_bare_2.png"), Vector2(3, 2))
	var at = Vector3(side * (5.645 + to_x) / 2.0, WALK_Y + SLAB_Y - 0.01, z)
	var size = Vector3(to_x - 5.645, 0.02, width)
	block_mesh("Ground", at, size, mat)
	underfoot(body(at, size), "stone")
	verge_cuts.append([side, z - width / 2.0, z + width / 2.0])


# Entradas de auto: rampa en el cordón, cemento hasta el portón y, en varias, un
# auto metido de trompa, un poco en diagonal.
func driveways() -> void:
	for d in DRIVEWAYS:
		var side: float = d[0]
		var z: float = d[1]
		path_slab(side, z, 2.9, "driveway", Color(0.52, 0.51, 0.49))
		var tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		curb(tool, Vector2(side * 5.645, z - 1.45), Vector2(side * 5.645, z + 1.45), Vector2(-side, 0))
		var ramp = tool.commit()
		ramp.surface_set_material(0, material("driveway", Color.WHITE))
		mesh_node("Ground", "Ramp", ramp, Vector3.UP * (SLAB_Y - 0.003))
		if d[2].is_empty():
			continue
		var yaw = atan2(side, rng.randf_range(0.2, 0.34) * (1.0 if rng.randf() < 0.5 else -1.0))
		var path: String = CARS + d[2] + ".obj"
		var box: AABB = load(path).get_aabb()
		var half = (box.size.z * absf(sin(yaw)) + box.size.x * absf(cos(yaw))) * 0.35
		# Del lado del caminante queda más paso libre.
		var front_x = 9.2 if side > 0 else 8.5
		var at = Vector3(side * (front_x - half), WALK_Y - 0.03, z)
		surface(solid("Cars", path, at, yaw, 0.7), "metal")
		blob(Vector3(at.x, WALK_Y + 0.03, z), Vector2(box.size.z, box.size.x) * 0.85, 0.7)


# La entrada de casa: aplique cálido sobre la puerta, chapa amurada a un costado
# y la zona interactuable. `at` es el pie de la puerta. La vereda queda despejada.
func home_entrance(at: Vector3, side: float) -> void:
	var out = -side
	var lamp_glow = StandardMaterial3D.new()
	lamp_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_glow.albedo_color = Color(1.0, 0.8, 0.45)
	block_mesh("Home", at + Vector3(out * 0.12, 2.62, 0), Vector3(0.14, 0.14, 0.3), lamp_glow)
	block_mesh("Home", at + Vector3(out * 0.14, 2.72, 0), Vector3(0.24, 0.05, 0.4), material("cap", Color(0.22, 0.21, 0.2)))

	var porch = OmniLight3D.new()
	porch.name = "PorchLight"
	porch.light_color = Color(1.0, 0.66, 0.3)
	porch.light_energy = 3.8
	porch.omni_range = 6.0
	add(group("Home"), porch)
	porch.position = at + Vector3(out * 0.7, 2.4, 0)
	halo(at + Vector3(out * 0.25, 2.6, 0), Color(1.0, 0.7, 0.36), 0.9, 0.45)

	# La chapa, sobre el paño liso entre la puerta (+-1,05 m) y la ventana de al
	# lado (desde 2,5 m).
	var plate = at + Vector3(out * 0.06, 1.62, 1.6)
	block_mesh("Home", plate, Vector3(0.015, 0.23, 0.49), material("cap", Color(0.22, 0.21, 0.2)))
	number_plate(plate + Vector3(out * 0.012, 0, 0), out * PI / 2)

	# La primera vez que llega a esta altura de la vereda, lo dice.
	var arrival = Area3D.new()
	arrival.name = "HomeArrival"
	arrival.set_script(load("res://scripts/home_arrival.gd"))
	arrival.collision_layer = 0
	add(group("Home"), arrival)
	arrival.position = Vector3(side * 8.2, WALK_Y + 1.0, at.z + 0.8)
	var reach = BoxShape3D.new()
	reach.size = Vector3(5.4, 2.0, 3.5)
	var reach_shape = CollisionShape3D.new()
	reach_shape.shape = reach
	add(arrival, reach_shape)

	var area = Area3D.new()
	area.name = "HomeDoor"
	area.set_script(load("res://scripts/door.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.prompt = "[E] Enter house"
	area.target_scene = "res://scenes/house_interior.tscn"
	area.spawn = NodePath("SpawnDoor")
	add(group("Home"), area)
	area.position = at + Vector3(out * 0.07, 1.1, 0)
	var shape = BoxShape3D.new()
	# Fina: pegado a la puerta, la cámara no debe quedar dentro.
	shape.size = Vector3(0.1, 2.2, 1.3)
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(area, collision)

	# Donde aparece el jugador al salir: mirando hacia la calle.
	var spawn = Marker3D.new()
	spawn.name = "HomeSpawn"
	add(scene, spawn)
	spawn.position = at + Vector3(out * (HOME_SETBACK + 0.6), 0.05, 0)
	spawn.rotation.y = -out * PI / 2


# Reja baja de hierro sobre la línea municipal, con el portoncito abierto hacia
# adentro, y el jardincito que queda hasta la fachada.
func home_front(side: float, z: float, length: float, door_z: float) -> void:
	var iron = material("fence_iron", Color(0.07, 0.075, 0.08))
	var x = side * (FRONT + 0.06)
	var half_gate = 0.68
	var depth = HOME_SETBACK
	var middle = side * (FRONT + depth / 2.0)
	# El piso del jardín: la vereda base termina en FRONT.
	var yard = material("home_yard", Color(0.6, 0.58, 0.54), load(URBAN + "textures/metal_bare_2.png"), Vector2(1, 8))
	block_mesh("Ground", Vector3(middle, WALK_Y - 0.01, z), Vector3(depth, 0.02, length), yard)
	# El caminito por el césped, sin tocar la vereda de cemento.
	path_slab(side, door_z, 1.3, "paving", Color(0.62, 0.6, 0.55), 7.955)

	for run in [[z - length / 2.0, door_z - half_gate], [door_z + half_gate, z + length / 2.0]]:
		var width: float = run[1] - run[0]
		var center: float = (run[0] + run[1]) / 2.0
		var bars = [[Vector3(x, WALK_Y + 0.14, center), Vector3(0.04, 0.04, width)],
			[Vector3(x, WALK_Y + 0.98, center), Vector3(0.05, 0.05, width)]]
		var count = int(width / 0.18)
		for i in count + 1:
			bars.append([Vector3(x, WALK_Y + 0.55, run[0] + width * i / count), Vector3(0.025, 1.1, 0.025)])
		for end in run:
			bars.append([Vector3(x, WALK_Y + 0.6, end), Vector3(0.09, 1.2, 0.09)])
		boxes("Home", "Fence", bars, iron)
		body(Vector3(x, WALK_Y + 0.6, center), Vector3(0.1, 1.2, width))

	# La hoja abierta, contra un lado del paso (sin colisión).
	var hinge = door_z - half_gate - 0.01
	var leaf = []
	for y in [0.14, 0.98]:
		leaf.append([Vector3(side * (FRONT + 0.66), WALK_Y + y, hinge), Vector3(1.2, 0.04, 0.03)])
	for i in 8:
		leaf.append([Vector3(side * (FRONT + 0.1 + i * 0.165), WALK_Y + 0.56, hinge), Vector3(0.025, 0.92, 0.025)])
	boxes("Home", "Gate", leaf, iron)

	# Medianeras bajas a los costados del jardín.
	var brick = material("fence_brick", Color(0.85, 0.66, 0.56), load(URBAN + "textures/brick_wall.jpg"), Vector2(3, 1))
	for end in [-1.0, 1.0]:
		var at = Vector3(middle, WALK_Y + 0.65, z + end * (length / 2.0 - 0.08))
		block_mesh("Home", at, Vector3(depth, 1.3, 0.14), brick)
		body(at, Vector3(depth, 1.3, 0.14))


# Una ventana con la luz de adentro prendida: resplandor sumado sobre el vidrio.
func home_window(at: Vector3, side: float) -> void:
	var out = -side
	var glass = StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.5, 0.31, 0.11)
	var pane = QuadMesh.new()
	pane.size = Vector2(0.9, 1.85)
	pane.material = glass
	mesh_node("Home", "WindowGlow", pane, at + Vector3(out * 0.02, 1.38, 0)).rotation.y = out * PI / 2
	var wood = material("home_frame", Color(0.16, 0.1, 0.07))
	boxes("Home", "Mullions", [[at + Vector3(out * 0.035, 1.38, 0), Vector3(0.02, 1.85, 0.04)],
		[at + Vector3(out * 0.035, 1.7, 0), Vector3(0.02, 0.04, 0.9)]], wood)
	var spill = OmniLight3D.new()
	spill.name = "WindowLight"
	spill.light_color = Color(1.0, 0.66, 0.3)
	spill.light_energy = 0.7
	spill.omni_range = 2.2
	add(group("Home"), spill)
	spill.position = at + Vector3(out * 0.45, 1.3, 0)


# Chapa "1578" en píxeles, sin sombreado para que se lea de noche.
func number_plate(at: Vector3, yaw: float) -> void:
	var glyphs = ["010110010010111", "111100111001111", "111001001001001", "111101111101111"]  # 1 5 7 8
	var image = Image.create(17, 7, false, Image.FORMAT_RGB8)
	image.fill(Color(0.06, 0.09, 0.22))
	for i in glyphs.size():
		for y in 5:
			for x in 3:
				if glyphs[i][y * 3 + x] == "1":
					image.set_pixel(1 + i * 4 + x, 1 + y, Color(1.0, 0.95, 0.76))
	var plate_material = StandardMaterial3D.new()
	plate_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plate_material.albedo_texture = ImageTexture.create_from_image(image)
	plate_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var plate = QuadMesh.new()
	plate.size = Vector2(0.44, 0.18)
	plate.material = plate_material
	mesh_node("Home", "Number", plate, at).rotation.y = yaw


# Medidores, aires acondicionados y antenas de una casa.
func facade_details(side: float, front: float, z: float, length: float, height: float, door: int, flat_roof: bool, home := false) -> void:
	var door_z = z - length / 2.0 + 1.5 + door * 3.0
	var out = -side * PI / 2
	# En casa, del otro lado de la puerta: ahí va la chapa.
	prop_mesh("Details", "Fuse_box_001", Vector3(side * (front - 0.12), WALK_Y + 0.7, door_z + (-1.6 if home else 1.15)), out)
	if rng.randf() < 0.65:
		var window = (door + 1) % int(length / 3.0)
		prop_mesh("Details", "air-conditioning_006",
			Vector3(side * (front - 0.3), WALK_Y + 2.3, z - length / 2.0 + 1.5 + window * 3.0), out)
	if flat_roof and rng.randf() < 0.6:
		var antenna = pick(["Antenna_", "Antenna_01", "Antenna_02"])
		prop_mesh("Details", antenna,
			Vector3(side * (front + 1.2), WALK_Y + height, z + rng.randf_range(-length / 3.0, length / 3.0)), rng.randf() * TAU)


# Edificio de departamentos (ventanas en las caras ±X).
# Devuelve (altura, x del fondo).
func block(side: float, z: float, length: float, index: int) -> Vector2:
	var kind = ["flat_square_brick", "flat_square_concrete", "flat_square_brick_alt"][index % 3]
	var s = (length - 0.3) / 17.0
	var sy = rng.randf_range(0.45, 0.7)
	place("Buildings", URBAN + "Buildings Prebuild/%s.glb" % kind,
		Vector3(side * (FRONT + 8.5 * s), WALK_Y, z), 0.0, Vector3(s, sy, s))
	body(Vector3(side * (FRONT + 4.75), 2.5, z), Vector3(9.5, 5, length))
	return Vector2(17.0 * sy, FRONT + 17.0 * s)


# Plazoleta: reja con entrada, césped, árboles, arbustos y bancos.
func park(side: float, z: float, length: float) -> void:
	floor_patch(Vector3(side * (FRONT + BACK) / 2, WALK_Y + GRASS_Y, z), Vector2(BACK - FRONT, length), "res://Assets/grass_psx.png")
	floor_patch(Vector3(side * 13.5, WALK_Y + SLAB_Y, z), Vector2(5, 3), "res://Assets/dirt_psx.png")

	# Reja en el frente, con un hueco de entrada en el centro.
	var run = (length - 3.6) / 2.0
	for direction in [-1.0, 1.0]:
		var count = int(ceil(run / 2.7))
		var width = run / count
		for i in count:
			var fence_z = z + direction * (1.8 + width * (i + 0.5))
			place("Fences", URBAN + "Fences/metal_fence/metalfence_both_sides_topbar.glb",
				Vector3(side * FRONT, WALK_Y, fence_z), PI / 2, Vector3(width / 2.7, 1, 1))
		body(Vector3(side * FRONT, 1.2, z + direction * (1.8 + run / 2)), Vector3(0.2, 2.0, run))
		place("Props", URBAN + "Cones & Barriers/Bollards/simple_bollard.glb", Vector3(side * FRONT, WALK_Y, z + direction * 1.9))
		post(Vector3(side * FRONT, WALK_Y, z + direction * 1.9), 0.15, 1.2)

	back_wall(side, z, length)

	# Bancos mirando al sendero.
	for direction in [-1.0, 1.0]:
		solid("Props", URBAN + "Bus stops/busstop_bench.glb", Vector3(side * 13.5, WALK_Y, z + direction * 2.3), PI / 2)
	solid("Props", URBAN + "Litter/TrashCan/trash_can.glb", Vector3(side * 12.0, WALK_Y, z + 3.4), 0.0, 0.8)

	var trees = int(length / 4.0)
	for i in trees:
		var tz = z - length / 2.0 + (i + 0.5) * length / trees
		var tx = 17.8 if i % 2 else 15.8
		plant(pick(PARK_TREES), Vector3(side * tx, WALK_Y, tz), rng.randf_range(0.42, 0.55), 0.3, CLEARANCE)
	for i in int(length / 2.5):
		var bz = z + rng.randf_range(-length / 2.0 + 0.8, length / 2.0 - 0.8)
		var bx = rng.randf_range(12.0, 18.8)
		# El sendero de entrada queda libre.
		if absf(bz - z) < 3.5 and bx < 16.5:
			bx = 18.5
		plant(pick(BUSHES), Vector3(side * bx, WALK_Y, bz), rng.randf_range(0.13, 0.2), 0.45)


# Terreno baldío: valla de chapa con un tramo caído, tierra, yuyos y basura.
func vacant(side: float, z: float, length: float) -> void:
	floor_patch(Vector3(side * (FRONT + BACK) / 2, WALK_Y + GRASS_Y, z), Vector2(BACK - FRONT, length), "res://Assets/dirt_psx.png")
	var count = int(length / 3.0)
	var opening = count / 2
	for i in count:
		if i == opening:
			continue
		var fence_z = z - length / 2.0 + 1.5 + i * 3.0
		var kind = "plackard_broken" if i == opening + 1 else "plackard_closed"
		place("Fences", URBAN + "Fences/plackard_wall/%s.glb" % kind, Vector3(side * FRONT, WALK_Y, fence_z), PI / 2)
		body(Vector3(side * FRONT, 1.5, fence_z), Vector3(0.3, 2.5, 3.0))
	back_wall(side, z, length)
	surface(solid("Props", URBAN + "Litter/Dumpsters/dumpster_full_lid_open.glb", Vector3(side * 17.5, WALK_Y, z - length / 4.0), PI / 2, 0.55), "metal")
	vacant_clutter(side, z, length)
	for i in 5:
		place("Props", URBAN + "Litter/Trash/trashbag_%d.glb" % (1 + i % 3),
			Vector3(side * rng.randf_range(12.5, 18.5), WALK_Y, z + rng.randf_range(-length / 2.5, length / 2.5)), rng.randf() * TAU)
	for i in 7:
		plant(pick(BUSHES), Vector3(side * rng.randf_range(14.0, 19.0), WALK_Y, z + rng.randf_range(-length / 2.0 + 1.0, length / 2.0 - 1.0)),
			rng.randf_range(0.1, 0.18), 0.35)
	plant("tree35", Vector3(side * 18.0, WALK_Y, z + length / 4.0), 0.45, 0.3, CLEARANCE)


func back_wall(side: float, z: float, length: float) -> void:
	var count = int(ceil(length / 4.0))
	var width = length / count
	for i in count:
		place("Walls", URBAN + "Fences/brick_fence/brick_wall.glb",
			Vector3(side * BACK, WALK_Y, z - length / 2.0 + width * (i + 0.5)), PI / 2, Vector3(width / 4.0, 1.3, 1))
	body(Vector3(side * (BACK + 0.25), 2.5, z), Vector3(0.5, 5, length))
	# Silueta de un edificio detrás.
	place("Buildings", URBAN + "Buildings Prebuild/flat_square_concrete.glb",
		Vector3(side * (BACK + 9), WALK_Y, z), 0.0, Vector3(0.6, rng.randf_range(0.4, 0.6), 0.6))


# Arbolado alineado en ambas veredas, cada 8 m, con su alcorque.
func street_trees() -> void:
	for side in [-1.0, 1.0]:
		var z = HALF - 6.0
		while z > -HALF + 4.0:
			var at = Vector3(side * 6.4, WALK_Y, z)
			# Donde entran los autos no hay árbol.
			if DRIVEWAYS.any(func(d): return d[0] == side and absf(d[1] - z) < 2.6):
				z -= 8.0
				continue
			floor_patch(at + Vector3.UP * SLAB_Y, Vector2(1.2, 1.2), "res://Assets/dirt_psx.png")
			plant(pick(STREET_TREES), at, rng.randf_range(0.45, 0.66), 0.3, CLEARANCE)
			z -= 8.0


func street_furniture() -> void:
	var cars = [["Car 05/Car5_Police", 4.3, 37, 0.0], ["Car 01/Car", -4.3, 37, PI], ["Car 03/Car3", -4.3, 2, PI],
		["Car 07/Car7", 4.3, 9, 0.0], ["Car 02/Car2", 4.3, -22, 0.0], ["Car 05/Car5_Taxi", -4.3, -44, PI],
		["Car 01/Car", 4.3, -55, 0.0], ["Car 03/Car3", -4.3, -61, PI]]
	for c in cars:
		var car = solid("Cars", CARS + c[0] + ".obj", Vector3(c[1], ROAD_Y, c[2]), c[3], 0.7)
		surface(car, "metal")
		var size: Vector3 = car.get_child(0).shape.size
		blob(Vector3(c[1], ROAD_Y + 0.015, c[2]), Vector2(size.x, size.z) * 1.35, 0.75)

	var warm = Color(1.0, 0.66, 0.3)
	var cold = Color(0.66, 0.76, 1.0)
	for i in LAMPS.size():
		lamp(LAMPS[i][0], LAMPS[i][1], cold if i % 4 == 2 else warm)


# Farola de vereda hecha con primitivas: base, columna, brazo sobre la calzada y
# cabezal. Las luces y el halo salen exactamente del cabezal.
func lamp(side: float, z: float, color: Color) -> void:
	var x = side * 5.95
	var head = Vector3(side * 4.85, WALK_Y + 5.2, z)
	var metal = material("lamp_metal", Color(0.3, 0.32, 0.34), load(URBAN + "textures/metal_bare_2.png"), Vector2(1, 4))
	pole_part(0.14, 0.45, Vector3(x, WALK_Y + 0.22, z), metal)
	pole_part(0.075, 5.3, Vector3(x, WALK_Y + 2.65, z), metal)
	block_mesh("Lamps", Vector3((x + head.x) / 2.0, WALK_Y + 5.3, z), Vector3(absf(x - head.x) + 0.1, 0.09, 0.09), metal)
	block_mesh("Lamps", head + Vector3.UP * 0.07, Vector3(0.62, 0.15, 0.32), metal)

	var glow = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color.lightened(0.25)
	var bulb = BoxMesh.new()
	bulb.size = Vector3(0.44, 0.05, 0.22)
	bulb.material = glow
	mesh_node("Lamps", "Bulb", bulb, head + Vector3.DOWN * 0.03)

	var spot = SpotLight3D.new()
	spot.name = "LampSpot"
	spot.light_color = color
	spot.light_energy = 9.0
	spot.spot_range = 11.0
	spot.spot_angle = 64.0
	spot.spot_attenuation = 0.7
	add(group("Lamps"), spot)
	spot.position = head + Vector3.DOWN * 0.1
	spot.rotation.x = -PI / 2

	var fill = OmniLight3D.new()
	fill.name = "LampFill"
	fill.light_color = color
	fill.light_energy = 0.9
	fill.omni_range = 6.5
	add(group("Lamps"), fill)
	fill.position = head + Vector3.DOWN * 0.25

	halo(head + Vector3.DOWN * 0.08, color, 3.2, 0.6)
	blob(Vector3(x, WALK_Y + 0.035, z), Vector2(0.9, 0.9), 0.7)
	post(Vector3(x, WALK_Y, z), 0.14, 5.0)


func pole_part(radius: float, height: float, at: Vector3, mat: Material) -> void:
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius * 0.85
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	mesh_node("Lamps", "Pole", mesh, at)


func halo(at: Vector3, color: Color, diameter: float, strength: float) -> void:
	var node = Sprite3D.new()
	node.name = "Halo"
	node.set_script(load("res://scripts/halo.gd"))
	node.color = color
	node.diameter = diameter
	node.strength = strength
	add(group("Halos"), node)
	node.position = at


# Sombra de contacto a ras del suelo.
func blob(at: Vector3, size: Vector2, strength := 0.6) -> void:
	var node = MeshInstance3D.new()
	node.name = "Blob"
	node.set_script(load("res://scripts/blob_shadow.gd"))
	node.size = size
	node.strength = strength
	add(group("Shadows"), node)
	node.position = at

# Postes de luz con cruceta y el tendido de cables, muy de barrio porteño.
func utility_poles() -> void:
	var cable = StandardMaterial3D.new()
	# Sin sombreado: el shader PSX haría titilar algo tan fino.
	cable.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cable.albedo_color = Color(0.015, 0.015, 0.02)
	for side in [-1.0, 1.0]:
		var first = 66.0 if side < 0 else 54.0
		for i in 6:
			var z = first - i * 24.0
			var at = Vector3(side * 7.7, WALK_Y, z)
			prop_mesh("Poles", "Electric_pole_001", at)
			post(at, 0.16, 6.0)
			blob(at + Vector3.UP * 0.035, Vector2(0.9, 0.9), 0.65)
			if i == 5:
				continue
			for offset in [-0.9, 0.0, 0.9]:
				var wire = BoxMesh.new()
				wire.size = Vector3(0.018, 0.018, 24.0)
				wire.material = cable
				mesh_node("Poles", "Cable", wire, Vector3(side * 7.7 + offset, WALK_Y + 6.45, z - 12.0))


# Tachos, bolsas y chapas en las veredas.
func sidewalk_clutter() -> void:
	for spot in [[-1.0, 57.0], [1.0, 46.0], [-1.0, 21.0], [1.0, 1.0], [-1.0, -21.0], [1.0, -44.0], [-1.0, -58.0]]:
		var side: float = spot[0]
		var z: float = spot[1]
		var at = Vector3(side * 7.3, WALK_Y, z)
		var can = prop_mesh("Props", "trash_can_metal", at).size
		post(at, maxf(can.x, can.z) / 2.0, can.y)
		prop_mesh("Props", "trash_can_metal_top", at + Vector3.UP * 0.86)
		var bags = ["Garbage_bag", "Garbage_bag_01", "Garbage_bag_02"]
		for i in 2:
			prop_mesh("Props", pick(bags), Vector3(side * rng.randf_range(7.2, 7.8), WALK_Y, z + 0.9 + i * 0.6), rng.randf() * TAU, 0.8)
	for spot in [[-8.8, 52.0], [8.8, 34.0], [-9.0, 6.0], [8.8, -30.0]]:
		metal_sheet(Vector3(spot[0], WALK_Y, spot[1]), Vector2(1.8, 1.4), rng.randf_range(-0.3, 0.3))


# Trastos abandonados en un baldío.
func vacant_clutter(side: float, z: float, length: float) -> void:
	var half = length / 2.0 - 1.2
	furniture("Barrel", Vector3(side * 13.0, WALK_Y, z - half), rng.randf() * TAU, 0.55, true, "metal")
	furniture("Barrel", Vector3(side * 13.6, WALK_Y, z - half + 0.8), rng.randf() * TAU, 0.55, true, "metal")
	furniture("Box", Vector3(side * 14.5, WALK_Y, z + half - 0.5), 0.5, 0.35, true)
	furniture("Box", Vector3(side * 15.3, WALK_Y, z + half - 0.3), 1.2, 0.28, true)
	furniture("GarbageBag", Vector3(side * 12.4, WALK_Y, z + half), 0.3, 0.35)
	furniture("Bottles", Vector3(side * 12.8, WALK_Y, z + 1.6), rng.randf() * TAU, 0.7)
	furniture("TrashCan", Vector3(side * 18.6, WALK_Y, z + 1.0), PI / 2, 0.38, true, "metal")
	furniture("Conditioner", Vector3(side * 16.0, WALK_Y, z - 1.0), 0.8, 0.5, true, "metal")
	var cardboard = char(0x421) + "ardboard"
	var flat = place("Ground", FURNITURE + "%s/%s.fbx" % [cardboard, cardboard], Vector3(side * 13.2, WALK_Y + 0.025, z - 0.4), 0.7, Vector3.ONE * 0.45)
	flat.set_script(load("res://scripts/foliage.gd"))
	flat.texture = load(FURNITURE + cardboard + "/cardboard.png")
	prop_solid("Couch", Vector3(side * 16.8, WALK_Y, z + 2.6), side * PI / 2 + 0.35)
	prop_solid("Armchair", Vector3(side * 15.2, WALK_Y, z + 2.0), side * PI / 2 - 0.6)
	metal_sheet(Vector3(side * 12.3, WALK_Y + 0.02, z), Vector2(2.0, 2.6), 0.15)


# Objetos recolectables: sin brillos, sobre cajas o cartón y cerca de una farola.
func items() -> void:
	# Barreta: baldío cerrado frente a casa, sobre el cajón.
	var crate := Vector3(-14.5, WALK_Y + 0.7, -49.7)
	pickup("barreta", "Crowbar", "A heavy rusted steel crowbar. Looks sturdy enough to pry open nailed wooden planks or stuck doors.",
		crate, flat_model("Crowbar", 0.95, Basis(Vector3.RIGHT, -PI / 2), 1.3), Vector3(0.9, 0.5, 0.9))

	# Linterna: caída en la vereda donde se abre la primera placita, encendida y
	# apuntando hacia su entrada.
	var torch := Vector3(9.7, WALK_Y, 41.4)
	pickup("linterna", "Flashlight", "A worn metal flashlight. Press [F] to toggle the beam.",
		torch, flat_model("Flashlight", 0.65, Basis(Vector3.BACK, -PI / 2), PI / 4), Vector3(0.75, 0.5, 0.75))
	torch_beam(group("Pickups").get_node("Pickup_linterna"), Vector3(1.0, -0.16, -1.0).normalized())
	# Llave: plazoleta de la izquierda del fondo, sobre un cajón.
	furniture("Box", Vector3(-12.5, WALK_Y, 31.3), -0.4, 0.25, true)
	pickup("llave", "Rusty Key", "An old key eaten by rust. No tag to say what it opens.",
		Vector3(-12.5, WALK_Y + 0.5, 31.3), key_model(), Vector3(0.75, 0.5, 0.75))

	# Nota: baldío de la izquierda, sobre el cartón (farola de z = -18).
	pickup("nota", "Crumpled Note", "\"I keep seeing that 56 bus late at night. It pulls up near the lot and the driver just sits there in the dark, staring straight at me without moving. I don't have a home, I'm just a drifter—so I'm packing my things and finding somewhere else to sleep tonight.\"",
		Vector3(-13.2, WALK_Y + 0.045, -12.4), paper_model(), Vector3(0.6, 0.4, 0.6))


func pickup(id: String, item_name: String, description: String, at: Vector3, model: Node3D, size: Vector3) -> void:
	var area = Area3D.new()
	area.name = "Pickup_" + id
	area.set_script(load("res://scripts/pickup_item.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.item_id = id
	area.item_name = item_name
	area.description = description
	add(group("Pickups"), area)
	area.position = at
	# La zona sobresale del soporte para que el rayo la encuentre antes.
	var shape = BoxShape3D.new()
	shape.size = size
	var collision = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = size.y / 2.0 - 0.1
	add(area, collision)
	add(area, model)
	# Las mallas creadas aquí se guardan con la escena; las de un FBX ya vienen en él.
	if model.scene_file_path.is_empty():
		for child in model.get_children():
			child.owner = scene


# El aviso municipal de la línea 56, pegado a un poste de la vereda del jugador,
# mirando hacia quien llega. Leerlo trae al colectivo (bus_56.gd).
func warning_notice() -> void:
	var normal := Vector3(1, 0, 1).normalized()
	var across := Vector3.UP.cross(normal)
	var at := Vector3(7.7, WALK_Y + 1.5, NOTICE_Z) + normal * 0.24
	var paper := QuadMesh.new()
	paper.size = Vector2(0.42, 0.54)
	paper.material = material("notice", Color(0.86, 0.82, 0.68))
	mesh_node("Pickups", "Notice", paper, at).rotation.y = PI / 4
	var front := at + normal * 0.004
	var header := QuadMesh.new()
	header.size = Vector2(0.36, 0.09)
	header.material = material("notice_red", Color(0.62, 0.09, 0.07))
	mesh_node("Pickups", "Header", header, front + Vector3.UP * 0.19).rotation.y = PI / 4
	var ink := material("ink", Color(0.16, 0.13, 0.12))
	for i in 7:
		var line := QuadMesh.new()
		line.size = Vector2(0.34 - (i % 3) * 0.05, 0.022)
		line.material = ink
		mesh_node("Pickups", "Line", line, front + Vector3.UP * (0.09 - i * 0.047) - across * (i % 3) * 0.025).rotation.y = PI / 4

	var light := OmniLight3D.new()
	light.name = "NoticeLight"
	light.light_color = Color(1.0, 0.86, 0.6)
	light.light_energy = 1.3
	light.omni_range = 2.4
	add(group("Pickups"), light)
	light.position = at + normal * 0.5 + Vector3.UP * 0.45

	var area := note("WarningNotice", "warning notice",
		"MUNICIPAL NOTICE — LINE 56 NIGHT SERVICE: Line 56 buses do NOT operate or stop during late-night hours. If you see a 56 bus on this street at night, DO NOT APPROACH IT. Walk straight home and lock your doors.",
		at + normal * 0.08, Vector3(0.55, 0.7, 0.55))
	area.glint = true
	area.glint_offset = Vector3(0.0, 0.36, 0.0)


# Hasta leer el aviso, el jugador no sale de su vereda: paredes invisibles en el
# cordón, sobre la línea de fachada, detrás del arranque y pasado el poste
# (sidewalk_barrier.gd las quita).
func sidewalk_barrier() -> void:
	var barrier := StaticBody3D.new()
	barrier.name = "SidewalkBarrier"
	barrier.set_script(load("res://scripts/sidewalk_barrier.gd"))
	barrier.notice_path = NodePath("../Pickups/WarningNotice")
	add(scene, barrier)

	var curb_x := 5.65
	var back_z := 62.0
	var front_z := NOTICE_Z - 4.0
	var length := back_z - front_z
	var width := FRONT - curb_x
	var middle_x := (curb_x + FRONT) / 2.0
	var middle_z := (back_z + front_z) / 2.0
	for wall_data in [["Curb", Vector3(curb_x - 0.1, 0, middle_z), Vector3(0.2, 4, length)],
			["Facades", Vector3(FRONT + 0.1, 0, middle_z), Vector3(0.2, 4, length)],
			["Back", Vector3(middle_x, 0, back_z + 0.1), Vector3(width, 4, 0.2)],
			["Front", Vector3(middle_x, 0, front_z - 0.1), Vector3(width, 4, 0.2)]]:
		var shape := BoxShape3D.new()
		shape.size = wall_data[2]
		var collision := CollisionShape3D.new()
		collision.name = wall_data[0]
		collision.shape = shape
		collision.position = wall_data[1] + Vector3.UP * (WALK_Y + 2.0)
		add(barrier, collision)


func note(node_name: String, title: String, text: String, at: Vector3, size: Vector3) -> Area3D:
	var area = Area3D.new()
	area.name = node_name
	area.set_script(load("res://scripts/examinable_note.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.title = title
	area.text = text
	add(group("Pickups"), area)
	area.position = at
	var shape = BoxShape3D.new()
	shape.size = size
	var collision = CollisionShape3D.new()
	collision.shape = shape
	add(area, collision)
	return area


# El haz de la linterna caída (pickup_item.gd lo hace parpadear).
func torch_beam(area: Node3D, direction: Vector3) -> void:
	var lens = direction * 0.2 + Vector3.UP * 0.09
	var beam = SpotLight3D.new()
	beam.name = "Beam"
	beam.light_color = Color(0.95, 0.96, 0.85)
	beam.light_energy = 5.0
	beam.spot_range = 6.0
	beam.spot_angle = 26.0
	beam.spot_attenuation = 0.8
	add(area, beam)
	beam.position = lens
	beam.basis = Basis.looking_at(direction)

	var spark = Sprite3D.new()
	spark.name = "Spark"
	spark.set_script(load("res://scripts/halo.gd"))
	spark.color = Color(0.95, 0.96, 0.85)
	spark.diameter = 0.35
	spark.strength = 0.5
	add(area, spark)
	spark.position = lens


# Modelo de "Street Furniture" acostado, con la base centrada en el origen.
func flat_model(model: String, s: float, lay: Basis, yaw: float) -> Node3D:
	var node: Node3D = load(FURNITURE + "%s/%s.fbx" % [model, model]).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	node.set_script(load("res://scripts/foliage.gd"))
	node.texture = load(FURNITURE + "%s/%s.png" % [model, model])
	var turn = Basis(Vector3.UP, yaw) * lay * Basis.from_scale(Vector3.ONE * s)
	var box: AABB = Transform3D(turn) * (node.transform * bounds(node))
	var pivot = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	node.transform = Transform3D(turn, -pivot) * node.transform
	return node


func key_model() -> Node3D:
	var model = Node3D.new()
	model.name = "Key"
	var rust = material("rust", Color(0.62, 0.34, 0.14))
	var ring = TorusMesh.new()
	ring.inner_radius = 0.025
	ring.outer_radius = 0.055
	ring.rings = 8
	ring.ring_segments = 4
	ring.material = rust
	var parts = [[ring, Vector3(-0.1, 0.015, 0)]]
	for piece in [[Vector3(0.18, 0.022, 0.026), Vector3(0.035, 0.015, 0)],
			[Vector3(0.022, 0.022, 0.05), Vector3(0.11, 0.015, 0.035)], [Vector3(0.022, 0.022, 0.035), Vector3(0.065, 0.015, 0.028)]]:
		var box = BoxMesh.new()
		box.size = piece[0]
		box.material = rust
		parts.append([box, piece[1]])
	for part in parts:
		var node = MeshInstance3D.new()
		node.mesh = part[0]
		node.position = part[1]
		model.add_child(node, true)
	model.rotation.y = 0.7
	return model


# Un papel arrugado: una malla con los vértices desparejos.
func paper_model() -> Node3D:
	var model = Node3D.new()
	model.name = "Paper"
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heights := []
	for i in 16:
		heights.append(rng.randf() * 0.022)
	for row in 3:
		for column in 3:
			for corner in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var x: int = column + corner[0]
				var y: int = row + corner[1]
				tool.set_uv(Vector2(x / 3.0, y / 3.0))
				tool.add_vertex(Vector3(x * 0.075 - 0.11, heights[y * 4 + x], y * 0.095 - 0.14))
	tool.generate_normals()
	var mesh = tool.commit()
	var paper = material("paper", Color(0.82, 0.78, 0.66))
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, paper)
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.rotation.y = 0.5
	model.add_child(node, true)
	return model


# Sonido ambiental de la calle (también suena tras el menú principal).
func ambience() -> void:
	var node = Node.new()
	node.name = "Ambience"
	node.set_script(load("res://scripts/ambient_audio.gd"))
	node.night_stream = load(SOUNDS + "52604__eric5335__town-or-suburbs-amb-summer-night.wav")
	node.owl_stream = load(SOUNDS + "810336__mokasza__owl-hooting.mp3")
	add(scene, node)


# Medianeras de plazas y baldíos: cierran los costados (hasta la altura del
# vecino) y el fondo, para que desde adentro no se vean huecos.
func party_walls() -> void:
	var brick = load(URBAN + "textures/brick_wall.jpg")
	var stucco = load(URBAN + "textures/sctucco.jpg")
	for i in built_lots.size():
		var lot = built_lots[i]
		if lot.type in ["house", "block"]:
			continue
		var side: float = lot.side
		var paint = [["brick", Color(0.95, 0.8, 0.74), brick], ["stucco", Color(1.0, 0.95, 0.86), stucco]][i % 2]
		# direction: +1 es el vecino de +z (el anterior en la lista), -1 el otro.
		for direction in [1.0, -1.0]:
			var j: int = i - int(direction)
			var height := 5.0
			var depth: float = BACK + 0.5
			if j >= 0 and j < built_lots.size() and built_lots[j].side == side:
				height = maxf(height, built_lots[j].height)
				depth = built_lots[j].depth
			var z: float = lot.z + direction * (lot.length / 2.0 - 0.18)
			wall(Vector3(side * (FRONT + depth) / 2.0, WALK_Y, z), Vector2(depth - FRONT, height), 0.0, paint)
		wall(Vector3(side * (BACK + 0.45), WALK_Y, lot.z), Vector2(lot.length, 5.0), PI / 2, paint)


# Paño de pared texturado con su remate; `at` es el centro de la base.
func wall(at: Vector3, size: Vector2, yaw: float, paint: Array) -> void:
	var mesh = PlaneMesh.new()
	mesh.orientation = PlaneMesh.FACE_Z
	mesh.size = size
	# Subdividido para que el mapeo afín no lo deforme.
	mesh.subdivide_width = int(size.x / 1.5)
	mesh.subdivide_depth = int(size.y / 1.5)
	var mat = material("%s %s" % [paint[0], size], paint[1], paint[2], size / 2.5)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	var node = mesh_node("PartyWalls", "Wall", mesh, at + Vector3.UP * size.y / 2.0)
	node.rotation.y = yaw
	var cap = BoxMesh.new()
	cap.size = Vector3(size.x, 0.15, 0.3)
	cap.material = material("cap", Color(0.22, 0.21, 0.2))
	var top = mesh_node("PartyWalls", "Cap", cap, at + Vector3.UP * size.y)
	top.rotation.y = yaw


# La calle continúa tras los extremos, entre paredes y edificios.
func beyond_ends() -> void:
	for direction in [1.0]:
		for i in int(BEYOND / 16):
			var z = direction * (HALF + 8 + i * 16)
			place("Road", URBAN + "Roads/Road type 1/road_1_straight.glb", Vector3(0, 0, z))
			for x in [-9.5, 9.5]:
				place("Road", URBAN + "Roads/Road sides/road_side_full.glb", Vector3(x, 0, z))
				if i > 0:
					place("Buildings", URBAN + "Buildings Prebuild/flat_square_concrete.glb",
						Vector3(x + signf(x) * 7.0, WALK_Y, z), 0.0, Vector3(0.65, rng.randf_range(0.4, 0.65), 0.65))
		for i in 4:
			for x in [-11.3, 11.3]:
				place("Walls", URBAN + "Fences/brick_fence/brick_wall.glb",
					Vector3(x, WALK_Y, direction * (HALF + 2 + i * 4)), PI / 2, Vector3(1, 1.6, 1))


# Un solo colectivo y su camino: baja por el carril derecho, rodea la rotonda
# en sentido antihorario y vuelve por el otro carril.
func bus() -> void:
	var curve = Curve3D.new()
	var r = BUS_RADIUS
	var from = deg_to_rad(55.0)
	var tangent = func(a: float) -> Vector3: return Vector3(sin(a), 0.0, -cos(a))
	var on_circle = func(a: float) -> Vector3: return Vector3(CIRCLE.x + r * cos(a), ROAD_Y, CIRCLE.y + r * sin(a))
	curve.add_point(Vector3(1.6, ROAD_Y, 112))
	curve.add_point(Vector3(1.6, ROAD_Y, -72), Vector3.ZERO, Vector3(0, 0, -4))
	var steps = 20
	var sweep = deg_to_rad(290.0)
	var handle = 4.0 / 3.0 * tan(sweep / steps / 4.0) * r
	for i in steps + 1:
		var a = from - sweep * i / steps
		var h: Vector3 = tangent.call(a) * handle
		var entry = -tangent.call(a) * 4.0 if i == 0 else -h
		var exit = tangent.call(a) * 4.0 if i == steps else h
		curve.add_point(on_circle.call(a), entry, exit)
	curve.add_point(Vector3(-1.6, ROAD_Y, -72), Vector3(0, 0, -4), Vector3.ZERO)
	curve.add_point(Vector3(-1.6, ROAD_Y, 112))
	var path = Path3D.new()
	path.name = "BusPath"
	path.curve = curve
	add(scene, path)

	var node = load("res://scenes/bus_56.tscn").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	# Posición de arranque en el editor; en juego la pone el camino.
	node.position = Vector3(1.6, ROAD_Y, 84)
	node.rotation.y = PI
	node.stalker = true
	node.trigger_path = NodePath("../Pickups/WarningNotice")
	add(scene, node)

# Cierres de los dos extremos: tapia, colisión y edificios al fondo.
func ends() -> void:
	for direction in [1.0]:
		for i in 11:
			# Hueco sobre la calzada: la calle sigue del otro lado.
			if absi(i - 5) <= 1:
				continue
			place("Walls", URBAN + "Fences/brick_fence/brick_wall.glb",
				Vector3(-20 + i * 4, ROAD_Y, direction * HALF), 0.0, Vector3(1, 1.3, 1))
		body(Vector3(0, 2.5, direction * (HALF + 0.25)), Vector3(44, 5, 0.6))
		for x in [-14.0, 14.0]:
			place("Buildings", URBAN + "Buildings Prebuild/flat_square_brick.glb",
				Vector3(x, ROAD_Y, direction * (HALF + 10)), PI / 2, Vector3(0.7, rng.randf_range(0.4, 0.65), 0.7))


func ground_collisions() -> void:
	body(Vector3(0, ROAD_Y - 0.5, 0), Vector3(48, 1, HALF * 2 + 4))
	# Veredas y parcelas, con el bordillo en rampa para subirlo caminando.
	for side in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for z in [-HALF, HALF]:
			for p in [Vector2(5.25, ROAD_Y), Vector2(5.65, WALK_Y), Vector2(BACK + 0.5, WALK_Y), Vector2(BACK + 0.5, ROAD_Y)]:
				points.append(Vector3(side * p.x, p.y, z))
		var shape = ConvexPolygonShape3D.new()
		shape.points = points
		collider(shape, Vector3.ZERO)


func environment() -> void:
	var sky_material = PanoramaSkyMaterial.new()
	sky_material.panorama = load("res://Assets/sky_night_psx.png")
	sky_material.filter = false
	var sky = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	var env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.55)
	env.ambient_light_energy = 0.38
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.085, 0.12)
	env.fog_density = 0.035
	env.fog_sky_affect = 0.3
	var world = WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = env
	add(scene, world)

	# La luz viene de donde se ve la luna en el cielo (ver generate_textures.gd).
	var azimuth = deg_to_rad(10.0)
	var elevation = deg_to_rad(27.0)
	var to_moon = Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))
	var moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.5, 0.6, 0.9)
	moon.light_energy = 0.25
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add(scene, moon)
	moon.basis = Basis.looking_at(-to_moon)


# Puntos despejados de la vereda para el botón UNSTUCK (player.gd elige el más
# cercano que esté libre).
func safe_spots() -> void:
	for side in [-1.0, 1.0]:
		for x in [9.4, 8.6]:
			var z := -HALF + 1.0
			while z < HALF:
				safe_spot(Vector3(side * x, WALK_Y, z))
				z += 2.0
	# En la rotonda, sobre la vereda de afuera (sin la boca de la calle).
	for i in 36:
		var a = TAU * i / 36.0
		var at = Vector3(CIRCLE.x + cos(a) * 14.3, WALK_Y, CIRCLE.y + sin(a) * 14.3)
		# Del lado de la calle, |x| chico es asfalto.
		if at.z < -HALF - 2.0 and (absf(at.x) > 6.5 or at.z < CIRCLE.y):
			safe_spot(at)


func safe_spot(at: Vector3) -> void:
	var spot = Marker3D.new()
	spot.name = "SafeSpot"
	spot.add_to_group("safe_spots", true)
	add(group("SafeSpots"), spot)
	spot.position = at


# ------------------------------------------------- los tres espacios abiertos

# Banco de plaza con respaldo; mira hacia `yaw` (0 = +X).
func bench(at: Vector3, yaw: float) -> void:
	var wood = material("bench_wood", Color(0.45, 0.3, 0.19), load(URBAN + "textures/metal_bare_2.png"), Vector2(3, 1))
	var iron = material("bench_iron", Color(0.1, 0.11, 0.11))
	var turn = Basis(Vector3.UP, yaw)
	var parts = [[Vector3(0.0, 0.45, 0.0), Vector3(0.46, 0.06, 1.7), wood],
		[Vector3(-0.24, 0.7, 0.0), Vector3(0.05, 0.16, 1.7), wood],
		[Vector3(-0.26, 0.9, 0.0), Vector3(0.05, 0.16, 1.7), wood]]
	for z in [-0.72, 0.72]:
		parts.append([Vector3(0.14, 0.22, z), Vector3(0.07, 0.44, 0.07), iron])
		parts.append([Vector3(-0.22, 0.5, z), Vector3(0.07, 1.0, 0.07), iron])
	for part in parts:
		var mesh = BoxMesh.new()
		mesh.size = part[1]
		mesh.material = part[2]
		mesh_node("Props", "Bench", mesh, at + turn * part[0]).rotation.y = yaw
	body(at + turn * Vector3(-0.04, 0.26, 0.0), Vector3(0.55, 0.52, 1.7), yaw)
	blob(at + Vector3.UP * 0.035, Vector2(1.1, 2.0).rotated(-yaw).abs(), 0.6)


# Placita abierta: sin reja, un banco, pasto ralo y un par de árboles al fondo.
func plaza_open(side: float, z: float, length: float) -> void:
	floor_patch(Vector3(side * (FRONT + BACK) / 2, WALK_Y + GRASS_Y, z), Vector2(BACK - FRONT, length), "res://Assets/grass_psx.png")
	floor_patch(Vector3(side * 12.6, WALK_Y + SLAB_Y, z + 0.5), Vector2(3, 5), "res://Assets/dirt_psx.png")
	back_wall(side, z, length)
	bench(Vector3(side * 15.6, WALK_Y, z - 1.5), PI if side > 0 else 0.0)
	for offset in [-4.0, 3.6]:
		plant(pick(PARK_TREES), Vector3(side * 17.6, WALK_Y, z + offset), rng.randf_range(0.42, 0.52), 0.3, CLEARANCE)
	for i in 8:
		plant(pick(BUSHES), Vector3(side * rng.randf_range(16.8, 19.2), WALK_Y, z + rng.randf_range(-length / 2.0 + 0.8, length / 2.0 - 0.8)),
			rng.randf_range(0.11, 0.18), 0.4)


# El rincón del vecino: reja con entrada, un solo banco y su propia farola.
func plaza_lit(side: float, z: float, length: float) -> void:
	floor_patch(Vector3(side * (FRONT + BACK) / 2, WALK_Y + GRASS_Y, z), Vector2(BACK - FRONT, length), "res://Assets/grass_psx.png")
	floor_patch(Vector3(side * 13.0, WALK_Y + SLAB_Y, z), Vector2(4, 4), "res://Assets/dirt_psx.png")
	var run = (length - 3.6) / 2.0
	for direction in [-1.0, 1.0]:
		var count = int(ceil(run / 2.7))
		var width = run / count
		for i in count:
			place("Fences", URBAN + "Fences/metal_fence/metalfence_both_sides_topbar.glb",
				Vector3(side * FRONT, WALK_Y, z + direction * (1.8 + width * (i + 0.5))), PI / 2, Vector3(width / 2.7, 1, 1))
		body(Vector3(side * FRONT, 1.2, z + direction * (1.8 + run / 2)), Vector3(0.2, 2.0, run))
	back_wall(side, z, length)
	bench(Vector3(side * 13.7, WALK_Y, z), PI if side > 0 else 0.0)
	post_lamp(Vector3(side * 14.3, WALK_Y, z - 1.7), Color(1.0, 0.72, 0.4), 2.4, 3.2)
	solid("Props", URBAN + "Litter/TrashCan/trash_can.glb", Vector3(side * 12.4, WALK_Y, z - 3.0), 0.0, 0.8)
	for offset in [-6.5, -2.0, 3.0, 7.0]:
		plant(pick(PARK_TREES), Vector3(side * 17.8, WALK_Y, z + offset), rng.randf_range(0.42, 0.55), 0.3, CLEARANCE)
	for offset in [-7.5, -5.5, 5.0, 6.8]:
		plant(pick(BUSHES), Vector3(side * 15.6, WALK_Y, z + offset), rng.randf_range(0.13, 0.2), 0.45)


# Baldío cerrado y oscuro: rejas con un solo paso, escombros y yuyos altos.
func lot_closed(side: float, z: float, length: float) -> void:
	floor_patch(Vector3(side * (FRONT + BACK) / 2, WALK_Y + GRASS_Y, z), Vector2(BACK - FRONT, length), "res://Assets/dirt_psx.png")
	var count = 9
	var width = length / count
	for i in count:
		if i == 4:
			continue
		var fence_z = z - length / 2.0 + (i + 0.5) * width
		place("Fences", URBAN + "Fences/metal_fence/metalfence_both_sides_topbar.glb",
			Vector3(side * FRONT, WALK_Y, fence_z), PI / 2, Vector3(width / 2.7, 1.25, 1))
		body(Vector3(side * FRONT, 1.5, fence_z), Vector3(0.2, 2.5, width))
	back_wall(side, z, length)
	vacant_clutter(side, z, length)
	surface(solid("Props", URBAN + "Litter/Dumpsters/dumpster_full_lid_open.glb", Vector3(side * 17.5, WALK_Y, z - 5.0), PI / 2, 0.55), "metal")
	for spot in [[16.0, 7.0, 0.35], [16.7, 7.6, 0.3], [13.0, -7.0, 0.32], [17.8, 3.0, 0.4]]:
		furniture("Box", Vector3(side * spot[0], WALK_Y, z + spot[1]), rng.randf() * TAU, spot[2], true)
	for i in 8:
		place("Props", URBAN + "Litter/Trash/trashbag_%d.glb" % (1 + i % 3),
			Vector3(side * rng.randf_range(12.0, 19.0), WALK_Y, z + rng.randf_range(-length / 2.3, length / 2.3)), rng.randf() * TAU)
	for i in 34:
		var bx = rng.randf_range(11.8, 19.2)
		var bz = z + rng.randf_range(-length / 2.0 + 0.8, length / 2.0 - 0.8)
		# El paso de entrada queda libre.
		if absf(bz - z) < 2.0 and bx < 15.5:
			bx += 4.0
		plant(pick(BUSHES), Vector3(side * bx, WALK_Y, bz), rng.randf_range(0.14, 0.26), 0.3)
	for offset in [-9.0, -2.0, 5.0, 10.0]:
		plant(pick(PARK_TREES), Vector3(side * rng.randf_range(16.5, 18.5), WALK_Y, z + offset), rng.randf_range(0.45, 0.58), 0.3, CLEARANCE)


# Farol bajo de plaza: un poste con su bombilla, luz y halo.
func post_lamp(at: Vector3, color: Color, energy: float, height: float) -> void:
	var metal = material("post_metal", Color(0.14, 0.17, 0.16))
	pole_part(0.07, height, at + Vector3.UP * height / 2.0, metal)
	var glow = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color.lightened(0.3)
	var bulb = SphereMesh.new()
	bulb.radius = 0.15
	bulb.height = 0.3
	bulb.radial_segments = 6
	bulb.rings = 3
	bulb.material = glow
	mesh_node("Lamps", "Globe", bulb, at + Vector3.UP * (height + 0.12))
	block_mesh("Lamps", at + Vector3.UP * (height + 0.3), Vector3(0.36, 0.06, 0.36), metal)
	var light = OmniLight3D.new()
	light.name = "PostLight"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 7.5
	add(group("Lamps"), light)
	light.position = at + Vector3.UP * (height + 0.05)
	halo(at + Vector3.UP * (height + 0.12), color, 1.8, 0.55)
	blob(at + Vector3.UP * 0.035, Vector2(0.6, 0.6), 0.6)
	post(at, 0.11, height)


# ---------------------------------------------------------------- la rotonda

func disk(radius: float, points := 64) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in points:
		var a = TAU * i / points
		result.append(CIRCLE + Vector2(cos(a), sin(a)) * radius)
	return result


func rect(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])


# Añade un triángulo mirando hacia arriba, partido hasta que sus lados sean cortos.
func flat_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tile: Vector2) -> void:
	var sides = [a.distance_to(b), b.distance_to(c), c.distance_to(a)]
	if sides.max() > 2.5:
		if sides[0] >= sides[1] and sides[0] >= sides[2]:
			flat_triangle(tool, a, (a + b) / 2.0, c, tile)
			flat_triangle(tool, (a + b) / 2.0, b, c, tile)
		elif sides[1] >= sides[2]:
			flat_triangle(tool, a, b, (b + c) / 2.0, tile)
			flat_triangle(tool, a, (b + c) / 2.0, c, tile)
		else:
			flat_triangle(tool, a, b, (c + a) / 2.0, tile)
			flat_triangle(tool, (c + a) / 2.0, b, c, tile)
		return
	# Godot toma como cara visible la de giro horario.
	var points = [a, b, c] if (b - a).cross(c - a).y < 0.0 else [a, c, b]
	for p in points:
		tool.set_normal(Vector3.UP)
		tool.set_uv(Vector2(p.x / tile.x, p.z / tile.y))
		tool.add_vertex(p)


func flat_mesh(polygons: Array, y: float, mat: Material, tile: Vector2) -> ArrayMesh:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for polygon in polygons:
		var indices = Geometry2D.triangulate_polygon(polygon)
		for i in range(0, indices.size(), 3):
			var p = []
			for k in 3:
				var v: Vector2 = polygon[indices[i + k]]
				p.append(Vector3(v.x, y, v.y))
			flat_triangle(tool, p[0], p[1], p[2], tile)
	var mesh = tool.commit()
	mesh.surface_set_material(0, mat)
	return mesh


# Cordón en rampa a lo largo de una línea: de `outer` (arriba) a `inner` (abajo).
func curb(tool: SurfaceTool, a: Vector2, b: Vector2, inward: Vector2) -> void:
	var top_a = Vector3(a.x, WALK_Y + 0.003, a.y)
	var top_b = Vector3(b.x, WALK_Y + 0.003, b.y)
	var low_a = Vector3(a.x + inward.x * 0.4, ROAD_Y + 0.003, a.y + inward.y * 0.4)
	var low_b = Vector3(b.x + inward.x * 0.4, ROAD_Y + 0.003, b.y + inward.y * 0.4)
	for t in [[top_a, top_b, low_b], [top_a, low_b, low_a]]:
		var points = t if (t[1] - t[0]).cross(t[2] - t[0]).y < 0.0 else [t[0], t[2], t[1]]
		for p in points:
			tool.set_normal(Vector3(inward.x * 0.37, 0.93, inward.y * 0.37))
			tool.set_uv(Vector2((p.x + p.z) / 2.0, p.y))
			tool.add_vertex(p)


func walkable(mesh: Mesh, kind: String) -> void:
	var shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	shape.backface_collision = true
	surface(collider(shape, Vector3.ZERO), kind)


func roundabout() -> void:
	var road_radius = ROAD_RADIUS
	var island_radius = ISLAND_RADIUS
	var front_radius = RING_RADIUS

	# Calzada: el círculo más el tramo que lo une con la calle.
	var road: PackedVector2Array = Geometry2D.merge_polygons(disk(road_radius), rect(-5.65, 5.65, CIRCLE.y, -71.9))[0]
	road = Geometry2D.intersect_polygons(road, rect(-40, 40, -130, -72))[0]
	var area: PackedVector2Array = Geometry2D.intersect_polygons(disk(27.0), rect(-40, 40, -130, -72))[0]
	var sidewalks = Geometry2D.clip_polygons(area, road)

	# La textura de la calle, recortada a una franja sin líneas pintadas.
	var image: Image = load(URBAN + "Roads/Road type 1/road_1_straight_road1_alt.png").get_image()
	if image.is_compressed():
		image.decompress()
	var asphalt_texture = ImageTexture.create_from_image(image.get_region(Rect2i(0, 18, image.get_width(), image.get_height() / 4)))
	var asphalt = material("asphalt", Color.WHITE, asphalt_texture)
	var paving = material("paving", Color.WHITE, load(URBAN + "Roads/Road sides/road_side_full_concrete_base.jpg"))
	mesh_node("Road", "Asphalt", flat_mesh([road], ROAD_Y + 0.002, asphalt, Vector2(8, 1.6)), Vector3.ZERO)
	var walk = flat_mesh(sidewalks, WALK_Y, paving, Vector2(3, 3))
	mesh_node("Ground", "Sidewalk", walk, Vector3.ZERO)
	walkable(walk, "stone")

	# Cordones de la vereda exterior y de la isleta.
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line = SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in road.size():
		var a = road[i]
		var b = road[(i + 1) % road.size()]
		# El borde de z = -72 es la boca de la calle: sin cordón.
		if a.y > -72.05 and b.y > -72.05:
			continue
		var inward = (b - a).orthogonal().normalized()
		if not Geometry2D.is_point_in_polygon((a + b) / 2.0 + inward * 0.05, road):
			inward = -inward
		curb(tool, a, b, inward)
	var island = disk(island_radius, 48)
	for i in island.size():
		var a = island[i]
		var b = island[(i + 1) % island.size()]
		curb(tool, a, b, ((a + b) / 2.0 - CIRCLE).normalized())
		# Línea amarilla alrededor de la isleta.
		var out_a = (a - CIRCLE).normalized()
		var out_b = (b - CIRCLE).normalized()
		flat_triangle(line, at_y(a + out_a * 0.75), at_y(b + out_b * 0.75), at_y(b + out_b * 0.87), Vector2.ONE)
		flat_triangle(line, at_y(a + out_a * 0.75), at_y(b + out_b * 0.87), at_y(a + out_a * 0.87), Vector2.ONE)
	var curbs = tool.commit()
	curbs.surface_set_material(0, material("curb", Color(0.62, 0.61, 0.57)))
	mesh_node("Ground", "Curbs", curbs, Vector3.ZERO)
	walkable(curbs, "stone")
	var paint = line.commit()
	paint.surface_set_material(0, material("road_paint", Color(0.72, 0.6, 0.18)))
	mesh_node("Road", "Line", paint, Vector3.ZERO)

	# Isleta: pasto, matas, arbustos, tres árboles y la farola central.
	var grass = material("island_grass", Color.WHITE, load("res://Assets/grass_psx.png"))
	var lawn = flat_mesh([island], WALK_Y + 0.004, grass, Vector2(2, 2))
	mesh_node("Ground", "Island", lawn, Vector3.ZERO)
	walkable(lawn, "grass")
	var middle = Vector3(CIRCLE.x, WALK_Y, CIRCLE.y)
	post_lamp(middle, Color(1.0, 0.68, 0.34), 2.6, 4.4)
	for tree in [[Vector3(-2.3, 0, 1.0), 0.52], [Vector3(2.0, 0, -1.6), 0.4], [Vector3(0.9, 0, 2.4), 0.3]]:
		plant(pick(PARK_TREES), middle + tree[0], tree[1], 0.3, CLEARANCE)
	for i in 10:
		var a = TAU * i / 10.0 + rng.randf_range(-0.2, 0.2)
		plant(pick(BUSHES), middle + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.9, 3.9), rng.randf_range(0.09, 0.17), 0.3)
	for i in 46:
		var a = rng.randf() * TAU
		tuft(middle + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.6, ISLAND_RADIUS - 0.35))

	ring_houses(front_radius)
	for degrees in [180.0, 270.0, 360.0]:
		var a = deg_to_rad(degrees)
		var reach = RING_RADIUS - 2.3
		post_lamp(Vector3(CIRCLE.x + cos(a) * reach, WALK_Y, CIRCLE.y + sin(a) * reach), Color(1.0, 0.66, 0.3), 2.2, 3.6)
	body(Vector3(0, ROAD_Y - 0.5, -96), Vector3(64, 1, 50))


func at_y(p: Vector2) -> Vector3:
	return Vector3(p.x, ROAD_Y + 0.012, p.y)


# Casas mirando al centro, de una y dos plantas, en todo el perímetro menos la
# boca de la calle.
func ring_houses(radius: float) -> void:
	var count = 10
	# Ángulo con el que el frente de las casas llega a la línea de fachada.
	var mouth = asin(FRONT / radius)
	var first = PI / 2 + mouth
	var step = (TAU - mouth * 2.0) / count
	for n in count:
		var a = first + step * (n + 0.5)
		var out = Vector3(cos(a), 0, sin(a))
		var along = Vector3(-sin(a), 0, cos(a))
		var front = Vector3(CIRCLE.x, WALK_Y, CIRCLE.y) + out * radius
		var style = ["brick", "stuco", "fancy_brick", "stuco"][n % 4]
		var floors = [1, 2, 1, 1, 2][n % 5]
		var door = rng.randi() % 3
		for storey in floors:
			for i in 3:
				var piece = style + "_wall_window_%d" % (1 + n % 2)
				if storey == 0 and i == door:
					piece = style + ("_wall_old_door_indent" if n % 2 else "_wall_metal_door_indent")
				place("Houses", URBAN + "Building Parts/%s.glb" % piece, front + along * (i - 1) * 3.0 + Vector3.UP * storey * 3.0, -a)
		var height = floors * 3.0
		var paint = house_paint(style)
		var parts = [[Vector3(6, height, 8.9), 3.15, height / 2.0]]
		if floors == 2 or n % 3 == 0:
			gable_roof(front + Vector3.UP * height, out, along, 9.1, paint)
		else:
			parts.append([Vector3(0.45, 0.4, 9.2), 0.0, height + 0.2])
		for part in parts:
			var mesh = BoxMesh.new()
			mesh.size = part[0]
			mesh.material = paint
			mesh_node("Houses", "Box", mesh, front + out * part[1] + Vector3.UP * part[2]).rotation.y = -a
		body(front + out * 3.2 + Vector3.UP * 2.2, Vector3(6, 5, 9.3), -a)
		if n % 3 == 1:
			place("Buildings", URBAN + "Buildings Prebuild/flat_square_concrete.glb",
				front + out * 14.0, -a, Vector3(0.6, rng.randf_range(0.4, 0.6), 0.6))
	# Tapias en las dos esquinas, entre la última casa de la calle y la ronda.
	var corner = [["brick", Color(0.9, 0.74, 0.68), load(URBAN + "textures/brick_wall.jpg")]]
	var depth = -HALF - (CIRCLE.y + radius * cos(mouth))
	for x in [-FRONT, FRONT]:
		var at = Vector3(x, WALK_Y, -HALF - depth / 2.0)
		wall(at, Vector2(depth + 0.4, 3.2), PI / 2, corner[0])
		body(at + Vector3.UP * 1.6, Vector3(0.3, 3.2, depth + 0.4))


# Mata de pasto: unas briznas desparejas.
func tuft(at: Vector3) -> void:
	var tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a = rng.randf() * TAU
		var side = Vector3(cos(a), 0, sin(a)) * 0.025
		var lean = Vector3(cos(a + 1.6), 0, sin(a + 1.6)) * rng.randf_range(0.02, 0.14)
		for p in [-side, side, lean + Vector3.UP * rng.randf_range(0.14, 0.34)]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(p)
	var mesh = tool.commit()
	var shade = rng.randi() % 3
	var mat = material("tuft%d" % shade, [Color(0.24, 0.36, 0.14), Color(0.34, 0.4, 0.16), Color(0.44, 0.4, 0.2)][shade])
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	mesh_node("Details", "Tuft", mesh, at)


# ---------------------------------------------------------------- personajes

func characters() -> void:
	neighbour(Vector3(13.72, WALK_Y, -0.15))
	dog(Vector3(12.85, WALK_Y, -1.1), -PI / 2 + 0.3)

	hooded_walker(Vector3(-9.0, WALK_Y, 30))


func hooded_walker(at: Vector3) -> void:
	var folder = "res://Assets/Characters_psx_1.2/Characters_psx_1.2/Characters_psx_02/"
	var walker = AnimatableBody3D.new()
	walker.name = "HoodedWalker"
	walker.set_script(load("res://scripts/npc_hooded_walker.gd"))
	walker.skin_texture = load(folder + "Textures/Character_Killer_03.png")
	add(scene, walker)
	walker.position = at
	var model = load(folder + "Models/Rig/Killer_M/Character_Killer_03.fbx").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	add(walker, model)
	var shape = CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.8
	var collision = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.9
	add(walker, collision)


# El vecino sentado en el banco, mirando a la calle (-X).
func neighbour(seat: Vector3) -> void:
	var folder = "res://Assets/Characters_psx_1.2/Characters_psx_1.2/Characters_psx_02/"
	var area = Area3D.new()
	area.name = "Neighbour"
	area.set_script(load("res://scripts/npc_puppet_idle.gd"))
	area.collision_layer = 2
	area.collision_mask = 0
	area.skin_texture = load(folder + "Textures/Character_07.png")
	add(scene, area)
	area.position = seat
	var model = load(folder + "Models/Rig/Male/Character_07.fbx").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	# La cadera queda apenas sobre el asiento (0,48 m) y el modelo mira a -X.
	model.position = Vector3(0.0, -0.38, 0.0)
	model.rotation.y = -PI / 2
	add(area, model)
	var shape = BoxShape3D.new()
	shape.size = Vector3(1.1, 1.0, 0.9)
	var collision = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(-0.2, 0.85, 0.0)
	add(area, collision)


# Perro callejero sentado, mirando hacia su +Z local.
func dog(at: Vector3, yaw: float) -> void:
	var fur = material("dog_fur", Color.WHITE, brindle_texture())
	var muzzle = material("dog_muzzle", Color(0.75, 0.6, 0.45), brindle_texture())
	var dark = material("dog_dark", Color(0.1, 0.07, 0.05))
	var root_node = Node3D.new()
	root_node.name = "Dog"
	root_node.set_script(load("res://scripts/dog_idle.gd"))
	add(scene, root_node)
	root_node.position = at
	root_node.rotation.y = yaw
	var trunk = Node3D.new()
	trunk.name = "Body"
	add(root_node, trunk)
	var head = Node3D.new()
	head.name = "Head"
	add(root_node, head)
	head.position = Vector3(0, 0.62, 0.16)
	var tail = Node3D.new()
	tail.name = "Tail"
	add(root_node, tail)
	tail.position = Vector3(0, 0.1, -0.24)

	# Torso en diagonal: ancas en el piso, pecho erguido.
	limb(trunk, Vector3(0, 0.19, -0.14), Vector3(0, 0.43, 0.08), 0.12, 0.125, fur)
	ball(trunk, Vector3(0, 0.19, -0.13), Vector3(0.14, 0.14, 0.14), fur)
	ball(trunk, Vector3(0, 0.42, 0.08), Vector3(0.125, 0.14, 0.12), fur)
	limb(trunk, Vector3(0, 0.46, 0.08), Vector3(0, 0.6, 0.16), 0.08, 0.06, fur)

	# Cabeza, hocico, trufa, ojos y orejas caídas.
	ball(head, Vector3(0, 0.045, 0.02), Vector3(0.095, 0.09, 0.1), fur)
	limb(head, Vector3(0, 0.025, 0.08), Vector3(0, 0.0, 0.2), 0.056, 0.038, muzzle)
	ball(head, Vector3(0, 0.0, 0.2), Vector3(0.038, 0.035, 0.03), muzzle)
	ball(head, Vector3(0, 0.02, 0.228), Vector3(0.022, 0.018, 0.016), dark)
	for side in [-1.0, 1.0]:
		ball(head, Vector3(side * 0.043, 0.07, 0.105), Vector3(0.012, 0.012, 0.01), dark)
		limb(head, Vector3(side * 0.07, 0.11, 0.0), Vector3(side * 0.125, 0.0, 0.015), 0.035, 0.018, dark)

		# Patas delanteras: hombro, codo, muñeca y mano.
		limb(root_node, Vector3(side * 0.085, 0.38, 0.1), Vector3(side * 0.09, 0.2, 0.13), 0.05, 0.034, fur)
		limb(root_node, Vector3(side * 0.09, 0.2, 0.13), Vector3(side * 0.09, 0.035, 0.16), 0.033, 0.026, fur)
		ball(root_node, Vector3(side * 0.09, 0.03, 0.19), Vector3(0.038, 0.03, 0.055), muzzle)
		# Patas traseras plegadas: muslo, canilla y pie apoyado.
		ball(root_node, Vector3(side * 0.12, 0.16, -0.12), Vector3(0.065, 0.13, 0.14), fur)
		limb(root_node, Vector3(side * 0.14, 0.13, 0.0), Vector3(side * 0.14, 0.04, -0.12), 0.038, 0.03, fur)
		limb(root_node, Vector3(side * 0.14, 0.035, -0.12), Vector3(side * 0.14, 0.03, 0.06), 0.028, 0.026, fur)
		ball(root_node, Vector3(side * 0.14, 0.028, 0.08), Vector3(0.036, 0.028, 0.05), muzzle)

	# Cola apoyada y curvada.
	limb(tail, Vector3.ZERO, Vector3(0.05, -0.06, -0.14), 0.035, 0.028, fur)
	limb(tail, Vector3(0.05, -0.06, -0.14), Vector3(0.18, -0.072, -0.17), 0.028, 0.014, fur)
	blob(at + Vector3.UP * 0.035, Vector2(0.7, 0.7), 0.6)
	post(at, 0.24, 0.7)

	var growl = AudioStreamPlayer3D.new()
	growl.name = "Growl"
	growl.stream = load(SOUNDS + "dog_growl.wav")
	growl.bus = &"UI"
	growl.unit_size = 3.0
	growl.max_distance = 14.0
	add(root_node, growl)
	growl.position = Vector3(0, 0.55, 0.25)


# Pelaje atigrado en píxeles: base marrón con rayas oscuras desparejas.
func brindle_texture() -> ImageTexture:
	if materials.has("brindle"):
		return materials.brindle
	var noise = RandomNumberGenerator.new()
	noise.seed = 56
	var image = Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var color = Color(0.68, 0.47, 0.26).lightened(noise.randf_range(0.0, 0.12))
			if sin(y * 1.15 + sin(x * 0.55) * 2.2) > 0.45 and noise.randf() < 0.85:
				color = Color(0.3, 0.2, 0.12)
			image.set_pixel(x, y, color.darkened(noise.randf_range(0.0, 0.18)))
	materials.brindle = ImageTexture.create_from_image(image)
	return materials.brindle


# Tramo redondeado entre dos puntos, más fino en la punta.
func limb(parent: Node, from: Vector3, to: Vector3, radius_from: float, radius_to: float, mat: Material) -> void:
	var mesh = CylinderMesh.new()
	mesh.bottom_radius = radius_from
	mesh.top_radius = radius_to
	mesh.height = from.distance_to(to)
	mesh.radial_segments = 7
	mesh.rings = 1
	mesh.material = mat
	var node = MeshInstance3D.new()
	node.mesh = mesh
	add(parent, node)
	node.position = (from + to) / 2.0
	node.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	ball(parent, from, Vector3.ONE * radius_from, mat)
	ball(parent, to, Vector3.ONE * radius_to, mat)


func ball(parent: Node, at: Vector3, radii: Vector3, mat: Material) -> void:
	var mesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = mat
	var node = MeshInstance3D.new()
	node.mesh = mesh
	add(parent, node)
	node.position = at
	node.scale = radii
