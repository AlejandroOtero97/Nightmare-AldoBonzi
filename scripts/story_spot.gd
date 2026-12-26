extends Area3D
## Punto interactuable de la historia. El jugador lo detecta por la capa 2 y
## muestra `prompt`; inactivo no tiene capa, así que no se ve ni responde.

signal used

var prompt := ""


func _ready() -> void:
	set_active(false)


func set_active(active: bool, text := "") -> void:
	prompt = text
	collision_layer = 2 if active else 0


func interact(_player: Node) -> void:
	used.emit()
