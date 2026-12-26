extends AnimatableBody3D
## Colectivo línea 56. Sigue el Path3D "BusPath": baja por la calle, rodea la
## rotonda y vuelve por el otro carril. En la partida (stalker) acecha al jugador: se acerca, espera, lo sigue cuando le da la
## espalda y huye si lo descubre. La carrocería y su textura salen de tools/generate_bus.gd.

const LIVERY_SHADER := preload("res://shaders/bus_livery.gdshader")
const LIVERY := preload("res://Assets/colectivo_56/bus_56_livery.png")
const BODY := preload("res://models/bus_56_body.res")
const SIGN_TEXT := "56 - ALDO BONZI"
const WHEEL_RADIUS := 0.48
# Tipografía de 5x7 píxeles, solo con los caracteres del cartel.
const FONT := {
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
	"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
	"A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
	"B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
	"D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
	"I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"N": ["10001", "11001", "10101", "10101", "10011", "10001", "10001"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
}

## En la partida acecha al jugador; en el menú solo hace el recorrido.
@export var stalker := false
## Nota cuya lectura hace aparecer el colectivo; hasta entonces no está.
## Vacío: acecha desde el principio.
@export var trigger_path: NodePath

@export_group("Llegada")
## Velocidad con la que entra, y frenada: se detiene en unos 2,3 s, mientras el
## jugador todavía lo está mirando.
@export var arrive_speed := 9.0
@export var arrive_braking := 3.8
## Metros por delante del jugador (-Z) donde se detiene.
@export var stop_ahead := 4.0
## Metros antes de ese punto en los que aparece.
@export var arrive_run := 11.0
## Lo que dura la mirada forzada al cerrar el aviso, y lo que dice el jugador.
@export var encounter_time := 2.5
@export var encounter_line := "Player: \"Wait... a 56? The notice just said they don't run at night...\""

@export_group("Acecho")
@export var approach_speed := 3.2
@export var creep_speed := 1.2
@export var flee_speed := 13.0
## Velocidad máxima de la huida mientras dobla en la rotonda.
@export var turn_speed := 6.5
## Metros detrás del jugador a los que aparece.
@export var spawn_behind := 24.0
## Distancia mínima (entre centros) que guarda al seguirlo.
@export var stalk_gap := 8.5
## El jugador "se va" cuando lo pasa por más de estos metros.
@export var passed_gap := 7.0
## Coseno del ángulo horizontal dentro del cual se considera que lo mira.
@export var look_dot := 0.6
@export var nod_time := 0.35
## Espera (segundos, al azar) antes de volver a pasar.
@export var return_delay_min := 20.0
@export var return_delay_max := 35.0

enum State { APPROACH, WAIT, STALK, SPOTTED, FLEE, GONE, DORMANT, ARRIVE }

@export_group("Recorrido")
@export var cruise_speed := 4.5
@export var acceleration := 0.9
@export var braking := 1.2
## Menú: z del carril de vuelta donde arranca.
@export var initial_z := 14.0
@export var restart_delay := 5.0
## Donde termina la calle recta y empieza la rotonda.
@export var turn_z := -72.0
@onready var _engine: AudioStreamPlayer3D = $EngineAudio
@onready var _brakes: AudioStreamPlayer3D = $BrakeAudio
@onready var _accel: AudioStreamPlayer3D = $AccelAudio
var _hazards: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _curve: Curve3D
# Metros recorridos sobre el camino.
var _s := 0.0
var _speed := 0.0
var _state := State.APPROACH
var _timer := 0.0
var _delay := 0.0
# Corrimiento en x para esquivar al jugador.
var _dodge := 0.0
# Todo menos las ruedas: es lo que cabecea al frenar de golpe.
var _visual := Node3D.new()
var _waiting := 0.0
var _blink := 0.0
# z donde frena al llegar.
var _stop_z := 0.0


func _ready() -> void:
	add_child(_visual)
	_add_body()
	_add_details()
	_add_wheels()
	_add_sign()
	_add_lamps()
	_add_glow()
	_curve = (get_node("../BusPath") as Path3D).curve
	if stalker:
		var trigger := get_node_or_null(trigger_path)
		if trigger == null or get_node("/root/InventoryManager").bus_summoned:
			# Espera a que el jugador exista para aparecer detrás de él.
			_spawn_behind_player.call_deferred()
		else:
			trigger.opened.connect(summon)
			trigger.closed.connect(_on_notice_closed)
			_hide_below()
			_state = State.DORMANT
	else:
		# El menú quita al jugador y desactiva el acecho antes de entrar al árbol.
		_start_at(_return_offset(initial_z))


# El motor suena mientras el colectivo está en la calle; el tono y el volumen
# siguen a la velocidad.
func _process(delta: float) -> void:
	var running := visible and _state != State.DORMANT and _state != State.GONE
	if running != _engine.playing:
		if running:
			_engine.play()
		else:
			_engine.stop()
	var blend := minf(4.0 * delta, 1.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, clampf(0.85 + _speed * 0.055, 0.85, 1.55), blend)
	# En el menú va más bajo, de fondo.
	var volume := -6.0 + minf(_speed, 7.0) * 0.8 - (0.0 if stalker else 7.0)
	_engine.volume_db = lerpf(_engine.volume_db, volume, blend)


func _physics_process(delta: float) -> void:
	if stalker:
		_stalk(delta)
		return
	_advance(cruise_speed, acceleration, delta)
	if _finished():
		# Fuera de vista: se oculta hasta la próxima pasada.
		if _waiting <= 0.0:
			_waiting = restart_delay
			hide()
		_waiting -= delta
		if _waiting <= 0.0:
			_start_at(_return_offset(turn_z))


func _finished() -> bool:
	return _s >= _curve.get_baked_length() - 0.05


# Metros de camino en los que el carril de ida (o el de vuelta) pasa por z.
func _outbound_offset(z: float) -> float:
	return _curve.get_point_position(0).z - z


func _return_offset(z: float) -> float:
	return _curve.get_baked_length() - (_curve.get_point_position(_curve.point_count - 1).z - z)


func _start_at(offset: float) -> void:
	show()
	_s = offset
	_speed = cruise_speed
	_waiting = 0.0
	_dodge = 0.0
	_place()


func _place() -> void:
	var length := _curve.get_baked_length()
	var at := _curve.sample_baked(_s)
	# La trompa apunta a donde va; se mira un tramo para que gire suave.
	var forward := _curve.sample_baked(minf(_s + 2.5, length)) - _curve.sample_baked(maxf(_s - 2.5, 0.0))
	# De una sola vez: con sync_to_physics, asignar posición y giro por separado
	# hace que lo segundo pise lo primero.
	transform = Transform3D(Basis(Vector3.UP, atan2(forward.x, forward.z)), at + Vector3(_dodge, 0.0, 0.0))


func _advance(target: float, rate: float, delta: float) -> void:
	_speed = move_toward(_speed, target, rate * delta)
	_s = minf(_s + _speed * delta, _curve.get_baked_length())
	_place()
	for wheel in _wheels:
		wheel.rotate_x(_speed * delta / WHEEL_RADIUS)


# ------------------------------------------------------------------- acecho

func _player() -> Node3D:
	return get_parent().get_node_or_null("Player") as Node3D


func _spawn_behind_player() -> void:
	var player := _player()
	var from: float = player.position.z if player else 0.0
	var z := clampf(from + spawn_behind, turn_z + 30.0, _curve.get_point_position(0).z)
	_start_at(_outbound_offset(z))
	_speed = approach_speed
	_set_state(State.APPROACH)


## Entra por la calle y frena delante del jugador; desde ahí acecha.
func summon() -> void:
	var player := _player()
	if _state != State.DORMANT or player == null:
		return
	get_node("/root/InventoryManager").bus_summoned = true
	_stop_z = maxf(player.position.z - stop_ahead, turn_z + 8.0)
	_start_at(_outbound_offset(_stop_z + arrive_run))
	_speed = arrive_speed
	_set_state(State.ARRIVE)


# Al cerrar el aviso que lo llamó (solo esa vez), el jugador no puede evitar
# darse vuelta a verlo llegar.
func _on_notice_closed() -> void:
	var player := _player()
	if _state == State.ARRIVE and player:
		player.watch(self, encounter_time, encounter_line)


# Fuera de la vista y sin estorbar: oculto y bajo la calle.
func _hide_below() -> void:
	hide()
	transform = Transform3D(basis, Vector3(position.x, -30.0, position.z))


func _set_state(state: State) -> void:
	# Frenos de aire al detenerse (al llegar ya sonaron); acelerón al escapar.
	if state == State.WAIT and _state == State.APPROACH:
		_brakes.play()
	elif state == State.FLEE:
		_accel.play()
	_state = state
	_timer = 0.0
	_visual.rotation.x = 0.0
	_set_hazards(false)


func _stalk(delta: float) -> void:
	var player := _player()
	if player == null or _state == State.DORMANT:
		return
	_timer += delta
	if _state == State.GONE:
		if _timer >= _delay:
			_spawn_behind_player()
		return

	# En la ida: metros que el jugador lleva por delante del centro (-Z).
	var outbound := _s < _outbound_offset(turn_z)
	var gap := position.z - player.position.z
	var in_path := absf(player.position.x - position.x) < 1.7
	# En cualquier tramo: ¿lo tiene delante de la trompa?
	var to_player := player.position - position
	var ahead := to_player.dot(basis.z)
	var lateral := absf(to_player.dot(basis.x))
	var blocked := ahead > 0.0 and ahead < stalk_gap and lateral < 1.7

	match _state:
		State.ARRIVE:
			var room := position.z - _stop_z
			# El chillido empieza un poco antes de quedar quieto.
			if _speed < 3.5 and not _brakes.playing:
				_brakes.play()
			if room <= 0.1:
				_speed = 0.0
				_set_state(State.WAIT)
			else:
				_advance(minf(arrive_speed, sqrt(2.0 * arrive_braking * room) + 0.2), 12.0, delta)
		State.APPROACH:
			if outbound:
				# Se detiene al quedar parejo, o antes si el jugador está en su camino.
				var room := gap - (stalk_gap if in_path else 0.5)
				if room <= 0.05:
					_speed = 0.0
					_set_state(State.WAIT)
					return
				_advance(minf(approach_speed, maxf(sqrt(2.0 * braking * room), 0.3)), braking * 2.5, delta)
			elif blocked:
				_speed = 0.0
				_set_state(State.WAIT)
			else:
				_advance(approach_speed, braking * 2.5, delta)
		State.WAIT:
			_speed = 0.0
			# La trompa se hunde al terminar de frenar.
			_visual.rotation.x = sin(minf(_timer / nod_time, 1.0) * PI) * 0.02
			_set_hazards(fmod(_timer, 1.2) < 0.6)
			var left := gap > passed_gap if outbound else (not blocked and _timer > 2.0)
			if left and not _is_watched():
				_set_state(State.STALK)
		State.STALK:
			if _is_watched():
				_speed = 0.0
				_set_state(State.SPOTTED)
				return
			# Muy despacio; solo apura un poco si el jugador se aleja mucho.
			var target := creep_speed if gap < stalk_gap + 9.0 else creep_speed * 2.0
			if blocked or (outbound and gap >= 0.0 and gap <= stalk_gap):
				target = 0.0
			_advance(target, acceleration if target > _speed else braking * 3.0, delta)
		State.SPOTTED:
			# Frenazo: la trompa se hunde y vuelve.
			_visual.rotation.x = sin(minf(_timer / nod_time, 1.0) * PI) * 0.035
			if _timer >= nod_time:
				_set_state(State.FLEE)
		State.FLEE:
			var straight := position.z > turn_z + 4.0
			if not straight:
				_dodge = move_toward(_dodge, 0.0, 3.0 * delta)
			elif ahead > 0.0 and ahead < 16.0 and lateral < 1.7 and is_zero_approx(_dodge):
				# Lo esquiva por el otro carril.
				_dodge = signf(-position.x) * 0.01
			if straight and not is_zero_approx(_dodge):
				_dodge = move_toward(_dodge, signf(_dodge) * 3.2, 3.0 * delta)
			var top := flee_speed if straight else turn_speed
			_advance(0.0 if blocked else top, 5.0, delta)

	if _finished():
		hide()
		transform = transform.translated(Vector3.DOWN * 20.0)
		_delay = randf_range(return_delay_min, return_delay_max)
		_set_state(State.GONE)


# ¿Alguna parte del colectivo cae dentro de lo que el jugador tiene delante?
func _is_watched() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return false
	var forward := -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	for offset in [5.25, 0.0, -5.25]:
		var to_bus: Vector3 = to_global(Vector3(0.0, 1.5, offset)) - camera.global_position
		to_bus.y = 0.0
		if forward.dot(to_bus.normalized()) > look_dot:
			return true
	return false

func _set_hazards(on: bool) -> void:
	for hazard in _hazards:
		hazard.visible = on


func _add_body() -> void:
	var material := ShaderMaterial.new()
	material.shader = LIVERY_SHADER
	material.set_shader_parameter("albedo_tex", LIVERY)
	# Menos deformación afín: los letreros tienen que leerse.
	material.set_shader_parameter("affine_strength", 0.05)
	var body := MeshInstance3D.new()
	body.name = "Carroceria"
	body.mesh = BODY
	body.material_override = material
	_visual.add_child(body)


func _add_details() -> void:
	var green := _paint(Color(0.015, 0.2, 0.12))
	var black := _paint(Color(0.035, 0.037, 0.04))
	var white := _paint(Color(0.8, 0.81, 0.79))
	_add_box(Vector3(2.5, 0.2, 0.16), Vector3(0.0, 0.48, 5.29), green)
	_add_box(Vector3(2.52, 0.2, 0.14), Vector3(0.0, 0.48, -5.25), black)
	# Equipo de techo.
	_add_box(Vector3(1.7, 0.2, 2.6), Vector3(0.0, 3.16, -1.4), white)
	_add_box(Vector3(1.2, 0.1, 1.0), Vector3(0.0, 3.11, 2.4), white)
	for side in [-1.0, 1.0]:
		# Espejos con su brazo.
		_add_box(Vector3(0.3, 0.05, 0.05), Vector3(side * 1.36, 2.55, 5.12), black)
		_add_box(Vector3(0.05, 0.4, 0.05), Vector3(side * 1.48, 2.37, 5.14), black)
		_add_box(Vector3(0.14, 0.42, 0.22), Vector3(side * 1.48, 2.0, 5.16), black)
		# Zócalo entre las ruedas.
		_add_box(Vector3(0.04, 0.1, 4.3), Vector3(side * 1.25, 0.38, -0.7), black)
	# Estribos de las dos puertas (lado derecho, -X).
	for z in [-1.8, 3.6]:
		_add_box(Vector3(0.14, 0.05, 1.15), Vector3(-1.3, 0.42, z), _paint(Color(0.35, 0.36, 0.37)))


func _add_wheels() -> void:
	var tyre := _paint(Color(0.025, 0.025, 0.028))
	var rim := _paint(Color(0.3, 0.31, 0.32))
	var hub := _paint(Color(0.12, 0.12, 0.13))
	for z in [-3.5, 2.1]:
		for side in [-1.0, 1.0]:
			var wheel := Node3D.new()
			wheel.position = Vector3(side * 1.13, WHEEL_RADIUS, z)
			add_child(wheel)
			_wheels.append(wheel)
			_add_disc(wheel, WHEEL_RADIUS, 0.32, Vector3.ZERO, tyre)
			_add_disc(wheel, 0.28, 0.03, Vector3(side * 0.17, 0, 0), rim)
			_add_disc(wheel, 0.1, 0.05, Vector3(side * 0.19, 0, 0), hub)
			# Bulones: dejan ver que la rueda gira.
			for i in 6:
				var angle := i * TAU / 6.0
				_add_box(Vector3(0.02, 0.05, 0.05), Vector3(side * 0.19, sin(angle) * 0.18, cos(angle) * 0.18), hub, wheel)


func _add_sign() -> void:
	var image := Image.create(SIGN_TEXT.length() * 6 + 3, 11, false, Image.FORMAT_RGB8)
	image.fill(Color(0.03, 0.02, 0.01))
	for i in SIGN_TEXT.length():
		var glyph: Array = FONT.get(SIGN_TEXT[i], [])
		for y in glyph.size():
			for x in 5:
				if glyph[y][x] == "1":
					image.set_pixel(2 + i * 6 + x, 2 + y, Color(1.0, 0.72, 0.16))
	var material := _glow_material(Color.WHITE)
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_add_quad(Vector2(1.92, 0.25), Vector3(0.18, 2.83, 5.19), 0.0, material)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.2)
	light.light_energy = 0.5
	light.omni_range = 1.8
	light.position = Vector3(0.0, 2.8, 5.6)
	_visual.add_child(light)


func _add_lamps() -> void:
	var headlight := _glow_material(Color(1.0, 0.95, 0.78))
	var tail := _glow_material(Color(1.0, 0.05, 0.03))
	var amber := _glow_material(Color(1.0, 0.55, 0.05))
	for side in [-1.0, 1.0]:
		for x in [0.66, 0.97]:
			_add_quad(Vector2(0.15, 0.15), Vector3(side * x, 0.98, 5.31), 0.0, headlight)
		_add_quad(Vector2(0.16, 0.32), Vector3(side * 1.0, 1.0, -5.27), PI, tail)
		for z in [5.31, -5.27]:
			var x: float = side * (1.15 if z > 0 else 0.82)
			_hazards.append(_add_quad(Vector2(0.14, 0.14), Vector3(x, 1.1, z), 0.0 if z > 0 else PI, amber))
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.55, 0.05)
		flash.light_energy = 1.6
		flash.omni_range = 4.0
		flash.position = Vector3(side * 1.6, 1.0, 4.6)
		_visual.add_child(flash)
		_hazards.append(flash)


func _add_glow() -> void:
	for side in [-1.0, 1.0]:
		var halo := Sprite3D.new()
		halo.set_script(load("res://scripts/halo.gd"))
		halo.color = Color(1.0, 0.92, 0.7)
		halo.diameter = 1.5
		halo.strength = 0.32
		halo.position = Vector3(side * 0.81, 0.98, 5.5)
		_visual.add_child(halo)
	# La sombra no cabecea: va en el colectivo, a ras del asfalto.
	var shadow := MeshInstance3D.new()
	shadow.set_script(load("res://scripts/blob_shadow.gd"))
	shadow.size = Vector2(3.8, 12.4)
	shadow.strength = 0.75
	shadow.position.y = 0.015
	add_child(shadow)


# Material con sombreado: PsxMaterials lo sustituye por el shader PSX.
func _paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _glow_material(color: Color) -> StandardMaterial3D:
	var material := _paint(color)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Son fuentes de luz: se distinguen a través de la neblina.
	material.disable_fog = true
	return material


func _add_mesh(mesh: Mesh, at: Vector3, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	(parent if parent else _visual).add_child(node)
	return node


func _add_box(size: Vector3, at: Vector3, material: Material, parent: Node = null) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	_add_mesh(mesh, at, parent)


# Cilindro de pocas caras acostado sobre el eje X.
func _add_disc(parent: Node, radius: float, width: float, at: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = material
	_add_mesh(mesh, at, parent).rotation.z = PI / 2


func _add_quad(size: Vector2, at: Vector3, yaw: float, material: Material) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh.material = material
	var node := _add_mesh(mesh, at)
	node.rotation.y = yaw
	return node
