extends Area3D
## La vereda frente a casa: la primera vez que el jugador llega, lo dice.

@export var line := "Player: \"Finally home...\""

@onready var _story: Node = get_node("/root/InventoryManager")


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if body.name != "Player" or _story.home_seen:
		return
	_story.home_seen = true
	body.get_node("Hud").think(line, 2.5)
