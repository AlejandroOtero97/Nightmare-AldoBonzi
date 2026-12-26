extends Node
## Autoload InventoryManager: los ítems recogidos. Persiste al cambiar de escena;
## una partida nueva empieza con reset().

signal changed

## Miniaturas de 16x16 píxeles: cada letra es un color de PALETTE.
const ICONS := {
	"barreta": [
		"................", "..........rr....", ".........rrrr...", ".........rr.rr..",
		"........rr......", "........rr......", ".......rr.......", ".......rr.......",
		"......rr........", "......rr........", ".....rr.........", ".....rr.........",
		"....rr..........", "...drr..........", "...dd...........", "................"],
	"llave": [
		"................", "................", "....ooo.........", "...o...o........",
		"..o.....o.......", "..o.....ooooooo.", "..o.....ooooooo.", "...o...o....o.o.",
		"....ooo.....o.o.", "................", "................", "................",
		"................", "................", "................", "................"],
	"nota": [
		"................", "...wwwwwwww.....", "...wwwwwwwww....", "...wkkkkkwwww...",
		"...wwwwwwwwww...", "...wkkkkkkkww...", "...wwwwwwwwww...", "...wkkkkkwwww...",
		"...wwwwwwwwww...", "...wkkkkkkkww...", "...wwwwwwwwww...", "...wkkkwwwwww...",
		"...wwwwwwwwww...", "....wwww.wwww...", "................", "................"],
	"linterna": [
		"................", "................", "................", "..........yyy...",
		".........sssyy..", "........sssssy..", ".......gsssss...", "......ggggss....",
		".....ggkgg......", "....ggggg.......", "...ggggg........", "..ggggg.........",
		"..gggg..........", "...gg...........", "................", "................"],
}
const PALETTE := {
	"r": Color(0.62, 0.14, 0.1), "d": Color(0.3, 0.3, 0.32), "o": Color(0.7, 0.45, 0.2),
	"w": Color(0.82, 0.78, 0.64), "k": Color(0.22, 0.2, 0.18), "g": Color(0.34, 0.36, 0.38),
	"s": Color(0.62, 0.64, 0.66), "y": Color(1.0, 0.88, 0.45),
}

const PROPS := "res://Assets/Assets nuevos/Street Furniture/"
## Modelo 3D y textura de cada ítem; los que faltan usan una malla primitiva
## (item_models.gd).
const MODELS := {
	"barreta": [PROPS + "Crowbar/Crowbar.fbx", PROPS + "Crowbar/Crowbar.png"],
	"linterna": [PROPS + "Flashlight/Flashlight.fbx", PROPS + "Flashlight/Flashlight.png"],
}

## Cada ítem: {id, nombre, descripcion, cantidad, icono, mesh_scene_path, texture_path}.
var items: Array[Dictionary] = []
# Objetos del mapa ya recogidos, para que no reaparezcan al recargar la escena.
var _collected := {}
# Estado de la partida que sobrevive al cambio de escena.
var intro_pending := false
var flashlight_on := false
# Paso de la rutina en casa (house_routine.gd).
var routine_step := 0
# El cartel de la línea 56 ya se leyó: el colectivo anda suelto.
var bus_summoned := false
# Ya se dijo "Finally home...".
var home_seen := false
# Antes de dormir, opcionales: el arma en la mesita y la ropa cambiada.
var gun_stored := false
var changed_clothes := false


func add_item(id: String, item_name: String, description: String, quantity := 1) -> void:
	for item in items:
		if item.id == id:
			item.cantidad += quantity
			changed.emit()
			return
	var model: Array = MODELS.get(id, ["", ""])
	items.append({"id": id, "nombre": item_name, "descripcion": description,
		"cantidad": quantity, "icono": _icon(id),
		"mesh_scene_path": model[0], "texture_path": model[1]})
	changed.emit()


func has_item(id: String) -> bool:
	return items.any(func(item: Dictionary) -> bool: return item.id == id)


func mark_collected(key: String) -> void:
	_collected[key] = true


func was_collected(key: String) -> bool:
	return _collected.has(key)


func reset() -> void:
	items.clear()
	_collected.clear()
	intro_pending = false
	flashlight_on = false
	routine_step = 0
	bus_summoned = false
	home_seen = false
	gun_stored = false
	changed_clothes = false
	changed.emit()


func _icon(id: String) -> Texture2D:
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rows: Array = ICONS.get(id, [])
	for y in rows.size():
		for x in rows[y].length():
			if PALETTE.has(rows[y][x]):
				image.set_pixel(x, y, PALETTE[rows[y][x]])
	return ImageTexture.create_from_image(image)
