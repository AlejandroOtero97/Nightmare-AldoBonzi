extends Area3D
## Vecino sentado al estilo Puppet Combo: pose puesta sobre el esqueleto del
## modelo (hijo "Model"), respiración marcada y cabeza que gira a saltos, todo
## a pocos fotogramas por segundo. Con E no quiere que lo molesten.

@export var skin_texture: Texture2D
@export var fps := 12.0
@export var line := "Player: \"Better not bother him this late...\""
## Distancia a la que empieza a seguir al jugador con la cabeza.
@export var notice_distance := 7.0
## Giro máximo de la cabeza (radianes) y avance por fotograma.
@export var head_limit := 1.2
@export var head_step := 0.11

@export var npc_name := "Carlos"

var prompt: String:
	get:
		return "[E] Talk to %s" % npc_name

var _skeleton: Skeleton3D
var _clock := 0.0
var _tick := 0.0
var _yaw := 0.0
var _hold := 0.0
var _base_y := 0.0

@onready var _model: Node3D = $Model


func _ready() -> void:
	_base_y = _model.position.y
	if skin_texture:
		var material := StandardMaterial3D.new()
		material.albedo_texture = skin_texture
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		for mesh in _model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = material
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	_sit()


func interact(player: Node) -> void:
	player.get_node("Hud").think(line)


func _process(delta: float) -> void:
	_tick += delta
	var step := 1.0 / fps
	if _tick < step:
		return
	_tick = fmod(_tick, step)
	_clock += step

	# Respiración: el pecho se levanta y el cuerpo sube con él.
	var breath := sin(_clock * 1.9)
	_pose("Spine1", Basis(Vector3.RIGHT, 0.06 - breath * 0.045))
	_pose("Spine2", Basis(Vector3.RIGHT, 0.08 - breath * 0.07))
	_model.position.y = _base_y + breath * 0.012
	_turn_head(step)


# Gira de a saltos hacia el jugador (o hacia la calle) y se queda clavado.
func _turn_head(step: float) -> void:
	var target := 0.0
	var camera := get_viewport().get_camera_3d()
	if camera:
		var local := _model.to_local(camera.global_position)
		if Vector2(local.x, local.z).length() < notice_distance:
			target = clampf(atan2(local.x, local.z), -head_limit, head_limit)
	_hold -= step
	if _hold <= 0.0:
		_yaw = move_toward(_yaw, target, head_step)
		if is_equal_approx(_yaw, target) or randf() < 0.04:
			_hold = randf_range(0.5, 1.8)
	_pose("Neck", Basis(Vector3.UP, _yaw * 0.4))
	_pose("Head", Basis(Vector3.UP, _yaw))


func _sit() -> void:
	for leg in ["Left", "Right"]:
		_pose(leg + "UpLeg", Basis(Vector3.RIGHT, -PI * 0.49))
		# Las canillas quedan verticales aunque el muslo esté horizontal.
		_pose(leg + "Leg", Basis.IDENTITY)
		_pose(leg + "Foot", Basis.IDENTITY)
	_pose("Spine", Basis(Vector3.RIGHT, 0.05))
	for arm in ["Left", "Right"]:
		_pose(arm + "Arm", Basis(Vector3.RIGHT, -0.3))
		_pose(arm + "ForeArm", Basis(Vector3.RIGHT, -1.15))
		_pose(arm + "Hand", Basis(Vector3.RIGHT, -1.3))


# `turn` se aplica en el espacio del esqueleto sobre la pose de reposo, así no
# importa cómo estén orientados los ejes de cada hueso.
func _pose(bone_name: String, turn: Basis) -> void:
	var bone := _skeleton.find_bone("mixamorig_" + bone_name)
	if bone < 0:
		return
	var parent := _skeleton.get_bone_parent(bone)
	var wanted := turn * _skeleton.get_bone_global_rest(bone).basis
	var local := _skeleton.get_bone_global_pose(parent).basis.inverse() * wanted
	_skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
