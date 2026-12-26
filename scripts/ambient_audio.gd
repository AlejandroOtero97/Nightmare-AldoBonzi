extends Node
## Ambiente nocturno: atmósfera en bucle y un búho que canta de vez en cuando
## desde un punto al azar alrededor de la cámara. Todo va al bus "Ambient".

@export var night_stream: AudioStream
@export var owl_stream: AudioStream
@export var night_volume_db := -6.0
@export var owl_volume_db := -4.0
## Segundos entre cantos del búho.
@export var owl_min_delay := 18.0
@export var owl_max_delay := 45.0

var _night := AudioStreamPlayer.new()
var _owl := AudioStreamPlayer3D.new()
var _timer := Timer.new()


func _ready() -> void:
	# Sigue sonando en pausa, así el volumen se ajusta escuchándolo.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_night.stream = night_stream
	_night.bus = &"Ambient"
	_night.volume_db = night_volume_db
	add_child(_night)
	# Por si el archivo se importó sin bucle.
	_night.finished.connect(_night.play)
	if night_stream:
		_night.play()

	_owl.stream = owl_stream
	_owl.bus = &"Ambient"
	_owl.volume_db = owl_volume_db
	_owl.unit_size = 14.0
	_owl.max_distance = 80.0
	add_child(_owl)

	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_hoot)
	_schedule()


func _schedule() -> void:
	_timer.start(randf_range(owl_min_delay, owl_max_delay))


func _hoot() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera and owl_stream:
		var angle := randf() * TAU
		var distance := randf_range(10.0, 24.0)
		_owl.global_position = camera.global_position + Vector3(
			cos(angle) * distance, randf_range(3.0, 8.0), sin(angle) * distance)
		_owl.pitch_scale = randf_range(0.92, 1.07)
		_owl.play()
	_schedule()
