extends Node3D
## Perro sentado junto a Carlos: jadea, ladea la cabeza y a veces mueve la cola.

@export var fps := 8.0
## Distancia a la que gruñe, y segundos antes de poder repetirlo.
@export var growl_distance := 3.2
@export var growl_cooldown := 8.0

var _tick := 0.0
var _clock := 0.0
var _tilt := 0.0
var _wag := 0.0
var _quiet := 0.0
# Ya gruñó y el jugador sigue cerca.
var _warned := false

@onready var _body: Node3D = $Body
@onready var _head: Node3D = $Head
@onready var _tail: Node3D = $Tail
@onready var _growl: AudioStreamPlayer3D = $Growl


func _process(delta: float) -> void:
	_watch_player(delta)
	_tick += delta
	var step := 1.0 / fps
	if _tick < step:
		return
	_tick = fmod(_tick, step)
	_clock += step
	var breath := sin(_clock * 4.2)
	_body.scale = Vector3(1.0 + breath * 0.025, 1.0 + breath * 0.018, 1.0 + breath * 0.012)
	if randf() < 0.035:
		_tilt = 0.0 if _tilt != 0.0 else randf_range(-0.3, 0.3)
	_head.rotation = Vector3(breath * 0.03, 0.0, _tilt)
	if randf() < 0.025:
		_wag = 1.6
	_wag = maxf(_wag - step, 0.0)
	_tail.rotation.y = sin(_clock * 11.0) * 0.45 if _wag > 0.0 else 0.0


func _watch_player(delta: float) -> void:
	_quiet -= delta
	var player := get_parent().get_node_or_null("Player") as Node3D
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if distance > growl_distance + 1.5:
		_warned = false
	elif distance < growl_distance and not _warned and _quiet <= 0.0:
		_warned = true
		_quiet = growl_cooldown
		_growl.play()
