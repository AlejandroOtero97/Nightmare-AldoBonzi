extends AudioStreamPlayer
## Una pisada suelta según la superficie, en el bus "Footsteps".

## Recortes generados con tools/slice_footsteps.gd.
const STEPS := {
	"stone": [
		preload("res://Assets/Sounds/footsteps/stone_01.wav"),
		preload("res://Assets/Sounds/footsteps/stone_02.wav"),
		preload("res://Assets/Sounds/footsteps/stone_03.wav"),
		preload("res://Assets/Sounds/footsteps/stone_04.wav"),
		preload("res://Assets/Sounds/footsteps/stone_05.wav"),
		preload("res://Assets/Sounds/footsteps/stone_06.wav"),
		preload("res://Assets/Sounds/footsteps/stone_07.wav"),
		preload("res://Assets/Sounds/footsteps/stone_08.wav"),
	],
	"grass": [
		preload("res://Assets/Sounds/footsteps/grass_01.wav"),
		preload("res://Assets/Sounds/footsteps/grass_02.wav"),
		preload("res://Assets/Sounds/footsteps/grass_03.wav"),
		preload("res://Assets/Sounds/footsteps/grass_04.wav"),
		preload("res://Assets/Sounds/footsteps/grass_05.wav"),
	],
	"metal": [
		preload("res://Assets/Sounds/footsteps/metal_01.wav"),
		preload("res://Assets/Sounds/footsteps/metal_02.wav"),
		preload("res://Assets/Sounds/footsteps/metal_03.wav"),
		preload("res://Assets/Sounds/footsteps/metal_04.wav"),
		preload("res://Assets/Sounds/footsteps/metal_05.wav"),
	],
	# Vidrios rotos en la cocina (un solo recorte, varía el tono).
	"glass": [preload("res://Assets/Sounds/glass_step.wav")],
}

@export var walk_volume_db := -9.0
@export var sprint_volume_db := -5.0

var _last: AudioStream


func _ready() -> void:
	bus = &"Footsteps"
	max_polyphony = 3


func step(surface: String, sprinting: bool) -> void:
	# No hay grabación de madera: se usa la de piedra, más grave.
	var wood := surface == "wood"
	var options: Array = STEPS.get(surface, STEPS["stone"])
	var choice: AudioStream = options.pick_random()
	# Sin repetir el mismo recorte dos veces seguidas.
	while choice == _last and options.size() > 1:
		choice = options.pick_random()
	_last = choice
	stream = choice
	var glass := surface == "glass"
	pitch_scale = randf_range(0.82, 1.18) if glass else randf_range(0.95, 1.05) * (0.78 if wood else 1.0)
	volume_db = (sprint_volume_db if sprinting else walk_volume_db) + randf_range(-1.5, 0.0) + (3.0 if glass else 0.0)
	play()
