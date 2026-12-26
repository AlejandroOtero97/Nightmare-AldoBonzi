extends StaticBody3D
## Paredes invisibles del arranque: mantienen al jugador en su vereda hasta que
## lee y cierra el aviso de la línea 56. Al chocarlas, el jugador piensa en voz
## alta. Las formas las pone build_night_street.gd.

const TURN_BACK := "Player: \"I should just keep walking down this sidewalk toward home...\""
## Contra la pared de adelante, pasado el poste.
const LOOK_AT_POLE := "Player: \"Wait... there's something posted on that pole.\""

@export var notice_path: NodePath
## Segundos mínimos entre un pensamiento y el siguiente.
@export var cooldown := 6.0

var _player: CharacterBody3D
var _waiting := 0.0


func _ready() -> void:
	# El menú principal quita al jugador; tras leer el aviso ya no hay límites.
	_player = get_node_or_null("../Player") as CharacterBody3D
	if _player == null or get_node("/root/InventoryManager").bus_summoned:
		# queue_free() no es inmediato: sin esto, la física aún correría sin jugador.
		set_physics_process(false)
		queue_free()
		return
	get_node(notice_path).closed.connect(queue_free)


func _physics_process(delta: float) -> void:
	_waiting -= delta
	if _waiting > 0.0:
		return
	for i in _player.get_slide_collision_count():
		var hit := _player.get_slide_collision(i)
		if hit.get_collider() != self:
			continue
		var hud := _player.get_node("Hud")
		# Sin pisar los pensamientos del comienzo.
		if hud.is_opening():
			return
		var wall := hit.get_collider_shape() as Node
		hud.think(LOOK_AT_POLE if wall.name == &"Front" else TURN_BACK)
		_waiting = cooldown
		return
