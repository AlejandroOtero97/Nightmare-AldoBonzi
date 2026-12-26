extends Node3D
## El protagonista visto de afuera en la cinemática del despertar: acostado, se
## incorpora, baja las piernas por el borde y se pone de pie. El origen del nodo
## es la cadera; el modelo (hijo "Model") cuelga de él. La escena lo arma
## tools/build_house_interior.gd.

@export var skin_texture: Texture2D
## A pocos fotogramas por segundo, como el resto de los personajes.
@export var fps := 14.0

@export_group("Cadera")
@export var lying := Vector3(3.0, 0.79, -4.65)
@export var sitting := Vector3(3.0, 0.77, -4.6)
## Sentado en el borde de la cama.
@export var edge := Vector3(2.26, 0.75, -4.3)
@export var standing := Vector3(1.75, 1.07, -3.85)
## Hacia dónde mira ya de pie (radianes; 0 = +Z, la puerta).
@export var standing_yaw := -0.16

var _skeleton: Skeleton3D


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_texture = skin_texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for mesh in $Model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	_skeleton = $Model.find_children("*", "Skeleton3D", true, false)[0]
	hide()
	pose(0.0)


## 0 = acostado boca arriba, 1 = de pie junto a la cama.
func pose(progress: float) -> void:
	var steps := fps * 2.4
	progress = roundf(progress * steps) / steps
	var sit := smoothstep(0.0, 0.42, progress)
	var turn := smoothstep(0.4, 0.68, progress)
	var rise := smoothstep(0.68, 1.0, progress)

	# Acostado es la cadera girada: la cabeza queda hacia la cabecera (-Z).
	var pitch := -PI / 2 * (1.0 - sit)
	var yaw := lerpf(lerpf(0.0, -PI / 2, turn), standing_yaw, rise)
	position = lying.lerp(sitting, sit).lerp(edge, turn).lerp(standing, rise)
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

	# Las piernas quedan horizontales sobre la cama aunque el torso se levante;
	# al girar, las canillas caen por el borde; de pie, todo vuelve al reposo.
	var thigh := (-PI / 2 - pitch) * (1.0 - rise)
	var shin := thigh * (1.0 - turn)
	# Encorvado mientras está sentado.
	var hunch := 0.22 * sin(sit * PI * 0.5) * (1.0 - rise) + 0.3 * sin(rise * PI)
	var seated := sit * (1.0 - rise)

	_bend("Spine", hunch * 0.4)
	_bend("Spine1", hunch * 0.7)
	_bend("Spine2", hunch)
	_bend("Neck", hunch * 0.5)
	_bend("Head", hunch * 0.2)
	for side in ["Left", "Right"]:
		_bend(side + "UpLeg", thigh)
		_bend(side + "Leg", shin)
		_bend(side + "Foot", shin)
		_bend(side + "Arm", -0.3 * seated)
		_bend(side + "ForeArm", -0.95 * seated)
		_bend(side + "Hand", -1.0 * seated)


# Giro sobre X en el espacio del esqueleto, sobre la pose de reposo (igual que en
# npc_puppet_idle.gd, no importan los ejes propios de cada hueso).
func _bend(bone_name: String, angle: float) -> void:
	var bone := _skeleton.find_bone("mixamorig_" + bone_name)
	if bone < 0:
		return
	var parent := _skeleton.get_bone_parent(bone)
	var wanted := Basis(Vector3.RIGHT, angle) * _skeleton.get_bone_global_rest(bone).basis
	var local := _skeleton.get_bone_global_pose(parent).basis.inverse() * wanted
	_skeleton.set_bone_pose_rotation(bone, local.get_rotation_quaternion())
