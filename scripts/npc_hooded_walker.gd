extends AnimatableBody3D
## El hombre encapuchado que va y viene por la vereda de enfrente. Anima el
## esqueleto del modelo (hijo "Model") con un paso rígido a pocos fotogramas por
## segundo, se hamaca al avanzar y a veces se queda clavado.

@export var skin_texture: Texture2D
## Oscurece la textura para que sea apenas una silueta.
@export var skin_tint := Color(0.6, 0.6, 0.66)
@export var speed := 0.45
@export var fps := 10.0
## Extremos del recorrido (z).
@export var min_z := -56.0
@export var max_z := 52.0

var _skeleton: Skeleton3D
var _direction := -1.0
var _tick := 0.0
var _phase := 0.0
var _walking := 8.0
var _pause := 0.0

@onready var _model: Node3D = $Model


func _ready() -> void:
	# Mueve su propia transformación: nada de sincronizarla desde la física.
	sync_to_physics = false
	if skin_texture:
		var material := StandardMaterial3D.new()
		material.albedo_texture = skin_texture
		material.albedo_color = skin_tint
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		for mesh in _model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = material
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	rotation.y = PI
	_walk_pose(0.0)


func _physics_process(delta: float) -> void:
	_tick += delta
	var step := 1.0 / fps
	if _tick < step:
		return
	_tick = fmod(_tick, step)

	if _pause > 0.0:
		_pause -= step
		return
	_walking -= step
	if _walking <= 0.0:
		_walking = randf_range(6.0, 13.0)
		_pause = randf_range(1.2, 3.0)
		return

	position.z += _direction * speed * step
	if position.z <= min_z or position.z >= max_z:
		_direction = -_direction
		position.z = clampf(position.z, min_z, max_z)
		rotation.y = 0.0 if _direction > 0.0 else PI
		_pause = 3.0
	_phase += step * speed * 6.5
	_walk_pose(_phase)


func _walk_pose(phase: float) -> void:
	for i in 2:
		var side: String = ["Left", "Right"][i]
		var at := phase + PI * i
		# Muslo adelante y atrás; la rodilla se dobla al traer el pie.
		var thigh := -sin(at) * 0.42
		var knee := maxf(cos(at), 0.0) * 0.6
		_pose(side + "UpLeg", thigh)
		_pose(side + "Leg", thigh + knee)
		_pose(side + "Foot", thigh * 0.4)
		_pose(side + "Arm", sin(at) * 0.16)
		_pose(side + "ForeArm", sin(at) * 0.16 - 0.15)
	_pose("Spine1", 0.12)
	_pose("Head", 0.3)
	# Bamboleo de muñeco: el cuerpo entero se hamaca de un pie al otro.
	_model.rotation.z = sin(phase) * 0.045
	_model.position.y = absf(cos(phase)) * 0.035


# Giro sobre el eje lateral del esqueleto, aplicado a la pose de reposo.
func _pose(bone_name: String, angle: float) -> void:
	var bone := _skeleton.find_bone("mixamorig_" + bone_name)
	if bone < 0:
		return
	var parent := _skeleton.get_bone_parent(bone)
	var wanted := Basis(Vector3.RIGHT, angle) * _skeleton.get_bone_global_rest(bone).basis
	var local := _skeleton.get_bone_global_pose(parent).basis.inverse() * wanted
	_skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
