extends Area3D
## Objeto que se recoge mirándolo de cerca y pulsando E. El nodo y sus hijos (el
## modelo) desaparecen al recogerlo. Si tiene una luz como hija (la linterna
## caída), esta parpadea de forma irregular hasta entonces. Todos llevan un
## destello para encontrarlos en la oscuridad.

const GLINT := preload("res://scripts/glint.gd")

@export var item_id := ""
@export var item_name := ""
@export_multiline var description := ""
@export var quantity := 1
## Dónde brilla, respecto del ítem.
@export var glint_offset := Vector3(0.0, 0.14, 0.0)

var prompt: String:
	get:
		return "[E] Pick up %s" % item_name

@onready var _inventory: Node = get_node("/root/InventoryManager")

var _light: Light3D
var _energy := 0.0
var _clock := 0.0
var _dip := 0.0


func _ready() -> void:
	if _inventory.was_collected(_key()):
		queue_free()
	for child in get_children():
		if child is Light3D:
			_light = child
			_energy = child.light_energy
	set_process(_light != null)
	var glint := GLINT.new()
	glint.position = glint_offset
	add_child(glint)


# Vaivén suave y, cada tanto, un bajón corto como de pila gastada.
func _process(delta: float) -> void:
	_clock += delta
	_dip -= delta
	if _dip <= 0.0 and randf() < delta * 0.7:
		_dip = randf_range(0.05, 0.22)
	var level := 0.9 + 0.07 * sin(_clock * 11.0) + randf_range(-0.04, 0.04)
	_light.light_energy = _energy * (level * 0.3 if _dip > 0.0 else level)


func interact(_player: Node) -> void:
	_inventory.mark_collected(_key())
	_inventory.add_item(item_id, item_name, description, quantity)
	get_node("/root/UiAudio").play("pickup")
	# Fuera ya del rayo de interacción, aunque se libere al final del cuadro.
	collision_layer = 0
	queue_free()


func _key() -> String:
	return "%s/%s" % [item_id, name]
