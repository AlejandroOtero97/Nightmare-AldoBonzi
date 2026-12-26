extends CharacterBody3D
## Jugador en primera persona: mouse para mirar, WASD/flechas, Shift para correr.
## La sensibilidad del mouse sale de GameSettings; Esc lo gestiona el menú de pausa.

signal health_changed(value: int, maximum: int)

@export_group("Partida")
@export var max_health := 100
## Texto del HUD; cada escena pone el suyo.
@export var objective := "Go back home"

@export_group("Movimiento")
@export var walk_speed := 2.2
@export var sprint_speed := 4.6
@export var acceleration := 14.0

@export_group("Aguante")
## Segundos de carrera seguida.
@export var max_stamina := 6.0
## Segundos de aguante recuperados por segundo caminando o quieto.
@export var stamina_recovery := 1.0
## Agotado, no vuelve a correr hasta recuperar esta fracción.
@export_range(0.0, 1.0) var recovered_at := 0.5

@export_group("Cámara")
@export var max_pitch_degrees := 80.0
## Amplitud del cabeceo en metros (0 lo desactiva).
@export var bob_walk := 0.03
@export var bob_sprint := 0.06
## Metros por pisada: el cabeceo y el sonido avanzan con la distancia recorrida.
@export var walk_stride := 1.15
@export var sprint_stride := 1.55

## Balanceo al respirar, quieto (metros).
@export var breathing := 0.008
## Inclinación lateral al moverse de costado y al girar (grados).
@export var tilt_move := 1.4
@export var tilt_turn := 1.2

@export_group("Linterna")
@export var flashlight_energy := 4.0
@export var flashlight_range := 16.0
@export var flashlight_angle := 28.0
## Cuánto tarda en seguir a la mirada: menor = más retraso.
@export var flashlight_follow := 11.0

@export_group("Modelo")
## El FBX no trae la textura enlazada, así que se asigna aquí.
@export var skin_texture: Texture2D

@onready var _model: Node3D = $Model
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _ground_ray: RayCast3D = $GroundRay
@onready var _footsteps: Node = $Footsteps
# Por ruta y no por nombre global: así el script compila también desde tools/.
@onready var _settings: Node = get_node("/root/GameSettings")

var health := max_health:
	set(value):
		health = clampi(value, 0, max_health)
		health_changed.emit(health, max_health)

@onready var _interact_ray: RayCast3D = $Head/Camera3D/InteractRay
@onready var _hud: Node = $Hud

var _target: Object
var _flash := SpotLight3D.new()
var _turn := 0.0
var _roll := 0.0
var _clock := 0.0
var _pant := 0.0
var _stamina := 0.0
var _exhausted := false
@onready var _inventory: Node = get_node("/root/InventoryManager")
@onready var _audio: Node = get_node("/root/UiAudio")
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
# Cada múltiplo de PI es una pisada; empieza a media zancada.
var _bob_phase := PI * 0.5


func _ready() -> void:
	_apply_skin()
	# En primera persona el cuerpo taparía la vista.
	_model.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health = max_health
	# Para deslizar contra paredes, rejas y autos sin quedar enganchado.
	safe_margin = 0.02
	floor_max_angle = deg_to_rad(50.0)
	floor_constant_speed = true
	wall_min_slide_angle = deg_to_rad(5.0)
	_stamina = max_stamina
	_hud.setup(self)
	_add_flashlight()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("flashlight") and _inventory.has_item("linterna"):
		_toggle_flashlight()
		return
	if event.is_action_pressed("interact") and _target:
		_target.interact(self)
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		# screen_relative no depende del escalado del viewport de 480x360.
		var sensitivity: float = _settings.mouse_sensitivity
		rotate_y(-event.screen_relative.x * sensitivity)
		_turn += event.screen_relative.x * sensitivity
		var limit := deg_to_rad(max_pitch_degrees)
		_head.rotation.x = clampf(_head.rotation.x - event.screen_relative.y * sensitivity, -limit, limit)
	elif event is InputEventMouseButton and event.pressed and not captured:
		# En Web el navegador solo permite capturar el cursor tras un clic.
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := global_basis * Vector3(input.x, 0.0, input.y)
	var sprinting := _update_stamina(delta, input != Vector2.ZERO and Input.is_action_pressed("sprint"))
	var speed := sprint_speed if sprinting else walk_speed

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta

	move_and_slide()
	_update_head_bob(delta, sprinting)
	_update_interaction()


# Devuelve si de verdad corre: agotado, camina hasta recuperar el aliento.
func _update_stamina(delta: float, wants_to_run: bool) -> bool:
	var sprinting := wants_to_run and not _exhausted
	if sprinting:
		_stamina = maxf(_stamina - delta, 0.0)
		_exhausted = _stamina <= 0.0
	else:
		_stamina = minf(_stamina + stamina_recovery * delta, max_stamina)
		if _exhausted and _stamina >= max_stamina * recovered_at:
			_exhausted = false
	return sprinting


func _process(delta: float) -> void:
	_update_camera_sway(delta)
	if _flash.visible:
		# La linterna alcanza a la mirada con un pequeño retraso.
		var aim := _camera.global_basis.orthonormalized()
		_flash.global_basis = _flash.global_basis.orthonormalized().slerp(aim, 1.0 - exp(-flashlight_follow * delta))
		_flash.global_position = _camera.global_position + aim * Vector3(0.18, -0.16, 0.0)


func _update_camera_sway(delta: float) -> void:
	_clock += delta
	var local := velocity * global_basis
	# Respiración: solo cuando está quieto.
	var still := 1.0 - clampf(Vector2(local.x, local.z).length() / walk_speed, 0.0, 1.0)
	var breath := sin(_clock * 1.7) * still
	var wanted := deg_to_rad(-local.x / sprint_speed * tilt_move * 2.0 + clampf(_turn * 14.0, -1.0, 1.0) * tilt_turn)
	_turn = 0.0
	_roll = lerpf(_roll, wanted, minf(6.0 * delta, 1.0))
	# Jadeo: tras agotarse, la cámara cabecea rápido aunque siga caminando.
	_pant = move_toward(_pant, 1.0 if _exhausted else 0.0, delta * 1.5)
	var gasp := sin(_clock * 7.5) * _pant
	_camera.rotation = Vector3(breath * breathing * 0.35 + gasp * 0.012, 0.0, _roll)
	_camera.v_offset = breath * breathing + gasp * 0.022


func _add_flashlight() -> void:
	_flash.top_level = true
	_flash.light_color = Color(0.95, 0.96, 0.88)
	_flash.light_energy = flashlight_energy
	_flash.spot_range = flashlight_range
	_flash.spot_angle = flashlight_angle
	_flash.spot_attenuation = 0.8
	_flash.visible = _inventory.flashlight_on
	add_child(_flash)
	_flash.global_basis = _camera.global_basis


func _toggle_flashlight() -> void:
	_inventory.flashlight_on = not _inventory.flashlight_on
	_flash.visible = _inventory.flashlight_on
	_flash.global_basis = _camera.global_basis
	_audio.play("flashlight")


## Deja al jugador sin control (escenas guionadas). Sin física tampoco se abre
## el inventario.
func set_frozen(frozen: bool) -> void:
	set_physics_process(not frozen)
	set_process_unhandled_input(not frozen)
	velocity = Vector3.ZERO
	_target = null
	_hud.set_prompt("")
	_flash.visible = not frozen and _inventory.flashlight_on


## Botón UNSTUCK: lleva al punto despejado más cercano. Los puntos son Marker3D
## del grupo "safe_spots" que ponen los builders; en la casa llevan en el meta
## "room" el rectángulo (x, z) de su habitación y solo valen los de la actual.
func unstuck() -> void:
	# La consulta de física se hace ya despausado.
	await get_tree().physics_frame
	var spots := get_tree().get_nodes_in_group("safe_spots")
	var here := Vector2(global_position.x, global_position.z)
	var in_room := spots.filter(func(spot: Node) -> bool:
		return spot.has_meta("room") and (spot.get_meta("room") as Rect2).has_point(here))
	if not in_room.is_empty():
		spots = in_room
	spots.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))

	var shape: CollisionShape3D = $CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	for spot: Node3D in spots:
		# Apenas levantado, para que el suelo no cuente como obstáculo.
		var at := spot.global_position + Vector3.UP * 0.05
		query.transform = Transform3D(Basis.IDENTITY, at + shape.position)
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			global_position = at
			velocity = Vector3.ZERO
			return


## Mirada forzada: sin control durante `duration` segundos, la cabeza gira hacia
## `target` (lo sigue si se mueve) mientras el jugador dice `line`.
func watch(target: Node3D, duration: float, line: String, height := 1.6, turn_time := 1.1) -> void:
	set_frozen(true)
	# La linterna sigue como estaba.
	_flash.visible = _inventory.flashlight_on
	_hud.think(line, 2.0)
	var from := Vector2(rotation.y, _head.rotation.x)
	var tween := create_tween()
	tween.tween_method(func(time: float) -> void:
		var to := target.global_position + Vector3.UP * height - _head.global_position
		var weight := smoothstep(0.0, turn_time, time)
		rotation.y = lerp_angle(from.x, atan2(-to.x, -to.z), weight)
		_head.rotation.x = lerpf(from.y, atan2(to.y, Vector2(to.x, to.z).length()), weight),
		0.0, duration, duration)
	tween.tween_callback(set_frozen.bind(false))


func _update_interaction() -> void:
	var hit := _interact_ray.get_collider()
	_target = hit if hit and hit.has_method("interact") else null
	_hud.set_prompt(_target.prompt if _target else "")


func _update_head_bob(delta: float, sprinting: bool) -> void:
	# Velocidad real: contra una pared no hay cabeceo.
	var real := get_real_velocity()
	var speed := Vector2(real.x, real.z).length()
	var target := Vector3.ZERO
	if is_on_floor() and speed > 0.2:
		var stride := sprint_stride if sprinting else walk_stride
		var previous := _bob_phase
		_bob_phase += speed * delta / stride * PI
		# El pie toca el suelo en el punto más bajo del cabeceo.
		if floori(_bob_phase / PI) != floori(previous / PI):
			_footsteps.step(_surface_below(), sprinting)
		var amplitude := bob_sprint if sprinting else bob_walk
		target = Vector3(cos(_bob_phase) * amplitude * 0.5, absf(sin(_bob_phase)) * amplitude, 0.0)
	else:
		_bob_phase = PI * 0.5
	_camera.position = _camera.position.lerp(target, minf(12.0 * delta, 1.0))


func _surface_below() -> String:
	_ground_ray.force_raycast_update()
	var ground := _ground_ray.get_collider()
	if ground and ground.has_meta("surface"):
		return ground.get_meta("surface")
	return "stone"


func _apply_skin() -> void:
	if skin_texture == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_texture = skin_texture
	for mesh_instance in _model.find_children("*", "MeshInstance3D", true, false):
		mesh_instance.material_override = material
