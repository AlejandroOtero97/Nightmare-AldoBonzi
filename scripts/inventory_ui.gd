extends CanvasLayer
## Pantalla de STATUS e inventario (Tab). Va dentro de player.tscn: pausa la
## partida y libera el cursor mientras está abierta. A la izquierda, el retrato
## del protagonista y su electrocardiograma; a la derecha, el visor 3D.

const ECG := preload("res://scripts/ecg_monitor.gd")
const ITEM_MODELS := preload("res://scripts/item_models.gd")
const CHARACTERS := "res://Assets/Characters_psx_1.2/Characters_psx_1.2/Characters_psx_02/"
const PORTRAIT_MODEL := CHARACTERS + "Models/Rig/Male/Character_17_Police.fbx"
const PORTRAIT_TEXTURE := CHARACTERS + "Textures/Character_17_Police.png"

@export var protagonist_name := "Player"
## Giro automático del objeto (radianes por segundo).
@export var spin_speed := 0.7

@onready var _root: Control = $Root
@onready var _portrait: SubViewport = %Portrait
@onready var _viewer: SubViewport = %Viewer
@onready var _viewer_box: SubViewportContainer = %ViewerBox
@onready var _pivot: Node3D = %Pivot
@onready var _ecg: Control = %Ecg
@onready var _condition: Label = %Condition
@onready var _list: VBoxContainer = %Items
@onready var _empty: Label = %Empty
@onready var _name: Label = %ItemName
@onready var _description: Label = %ItemDescription
@onready var _pause_root: Control = get_node("../PauseMenu/Root")
@onready var _inventory: Node = get_node("/root/InventoryManager")
@onready var _audio: Node = get_node("/root/UiAudio")

var _selected := 0
var _dragging := false


func _ready() -> void:
	_root.hide()
	_set_rendering(false)
	%ProtagonistName.text = protagonist_name
	_viewer_box.gui_input.connect(_on_viewer_input)
	_build_portrait()


func _process(delta: float) -> void:
	if _root.visible and not _dragging:
		_pivot.rotate_y(spin_speed * delta)


# Antes que los controles: Tab también mueve el foco de la interfaz.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if _root.visible:
			close()
		elif _can_open():
			open()
		get_viewport().set_input_as_handled()
	elif _root.visible and event.is_action_pressed("ui_cancel"):
		# Esc cierra el inventario; no abre además el menú de pausa.
		close()
		get_viewport().set_input_as_handled()


func _can_open() -> bool:
	# Ni con la pausa abierta ni durante un fundido entre escenas.
	return not _pause_root.visible and not get_tree().paused and get_parent().is_physics_processing()


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_rendering(true)
	_refresh_status()
	_refresh_list()
	_root.show()
	_audio.play("confirm")


func close() -> void:
	_root.hide()
	_dragging = false
	_set_rendering(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_audio.play("cancel")


# Los SubViewport solo dibujan con la pantalla abierta.
func _set_rendering(on: bool) -> void:
	var mode := SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_portrait.render_target_update_mode = mode
	_viewer.render_target_update_mode = mode


func _build_portrait() -> void:
	var model: Node3D = load(PORTRAIT_MODEL).instantiate()
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(PORTRAIT_TEXTURE)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	model.rotation.y = 0.25
	_portrait.add_child(model)


func _refresh_status() -> void:
	var state: int = ECG.condition_for(get_parent().health)
	_ecg.condition = state
	_condition.text = ECG.NAMES[state]
	_condition.add_theme_color_override("font_color", ECG.COLORS[state])


func _refresh_list() -> void:
	for button in _list.get_children():
		_list.remove_child(button)
		button.queue_free()
	for i in _inventory.items.size():
		var item: Dictionary = _inventory.items[i]
		var button := Button.new()
		button.text = item.nombre if item.cantidad == 1 else "%s x%d" % [item.nombre, item.cantidad]
		button.icon = item.icono
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.toggle_mode = true
		button.pressed.connect(_select.bind(i))
		_list.add_child(button)
	_empty.visible = _inventory.items.is_empty()
	if _inventory.items.is_empty():
		_clear_viewer()
		_name.text = ""
		_description.text = ""
	else:
		_select(mini(_selected, _inventory.items.size() - 1), false)


func _select(index: int, clicked := true) -> void:
	_selected = index
	for i in _list.get_child_count():
		(_list.get_child(i) as Button).set_pressed_no_signal(i == index)
	var item: Dictionary = _inventory.items[index]
	_name.text = item.nombre
	_description.text = item.descripcion
	_show_model(item)
	if clicked and item.id == "nota":
		_audio.play("paper")


func _clear_viewer() -> void:
	for child in _pivot.get_children():
		_pivot.remove_child(child)
		child.queue_free()


# Centra el modelo en el origen y lo escala para que llene el visor.
func _show_model(item: Dictionary) -> void:
	_clear_viewer()
	_pivot.rotation = Vector3.ZERO
	var model: Node3D = ITEM_MODELS.build(item)
	var holder := Node3D.new()
	holder.add_child(model)
	_pivot.add_child(holder)
	var box := AABB()
	var first := true
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var local: Transform3D = holder.global_transform.affine_inverse() * mesh.global_transform
		var part: AABB = local * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	var scale_to := 1.0 / maxf(box.get_longest_axis_size(), 0.001)
	# Inclinado: los objetos largos se ven en diagonal.
	var turn := Basis(Vector3.BACK, -0.6) * Basis.from_scale(Vector3.ONE * scale_to)
	holder.transform = Transform3D(turn, -(turn * box.get_center()))


func _on_viewer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotate(Vector3.UP, event.relative.x * 0.012)
		_pivot.rotate(Vector3.RIGHT, event.relative.y * 0.012)
