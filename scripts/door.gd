extends Area3D
## Puerta interactuable: el jugador la mira de cerca y pulsa E.

const Transition := preload("res://scripts/scene_transition.gd")

@export var prompt := "[E] Enter house"
@export_file("*.tscn") var target_scene: String
## Nodo de la escena de destino donde aparece el jugador.
@export var spawn: NodePath


func interact(_player: Node) -> void:
	Transition.travel(get_tree(), target_scene, spawn)
