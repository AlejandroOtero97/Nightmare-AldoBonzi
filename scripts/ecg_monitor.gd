extends Control
## Electrocardiograma del panel STATUS: trazo y ritmo según la condición.

enum Condition { FINE, CAUTION, DANGER }

const COLORS := [Color(0.3, 1.0, 0.45), Color(1.0, 0.72, 0.15), Color(1.0, 0.18, 0.14)]
const NAMES := ["FINE", "CAUTION", "DANGER"]
## Latidos por segundo de cada condición.
const RATES := [0.9, 1.55, 2.3]
## Latidos que caben a lo ancho.
const BEATS := 2.5

var condition := Condition.FINE
var _clock := 0.0


static func condition_for(health: int) -> Condition:
	if health >= 75:
		return Condition.FINE
	return Condition.CAUTION if health >= 35 else Condition.DANGER


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_clock += delta * RATES[condition]
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.03, 0.02))
	var grid := Color(0.12, 0.25, 0.18, 0.6)
	for x in range(0, int(size.x), 12):
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
	for y in range(0, int(size.y), 12):
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)

	# El barrido avanza con el reloj; lo más viejo se apaga.
	var head := fmod(_clock / BEATS, 1.0) * size.x
	var color: Color = COLORS[condition]
	var previous := Vector2.ZERO
	var step := 2.0
	var x := 0.0
	while x <= size.x:
		var age := fposmod(head - x, size.x) / size.x
		var time := _clock - age * BEATS
		var point := Vector2(x, size.y * 0.62 - _wave(time) * size.y * 0.5)
		if x > 0.0 and age < 0.93:
			draw_line(previous, point, Color(color, 1.0 - age * 0.8), 1.5)
		previous = point
		x += step


func _wave(time: float) -> float:
	var phase := fposmod(time, 1.0)
	var value := _bump(phase, 0.18, 0.035, 0.14) - _bump(phase, 0.37, 0.012, 0.18) \
		+ _bump(phase, 0.41, 0.014, 1.0) - _bump(phase, 0.45, 0.014, 0.35) + _bump(phase, 0.65, 0.05, 0.22)
	if condition == Condition.DANGER:
		# Errático: latidos desiguales y temblor de fondo.
		value *= 0.55 + 0.45 * sin(floorf(time) * 2.7)
		value += sin(time * 37.0) * 0.07 + sin(time * 13.0) * 0.09
	return value


func _bump(phase: float, at: float, width: float, height: float) -> float:
	return height * exp(-pow((phase - at) / width, 2.0))
