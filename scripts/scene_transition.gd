extends CanvasLayer
## Fundido a negro entre escenas, con el sonido de la puerta.
## Vive en la raíz mientras dura, así que sobrevive al cambio de escena.

const DOOR_SOUND := "res://Assets/Sounds/door_open.wav"
const FADE := 0.5


static func travel(tree: SceneTree, scene_path: String, spawn: NodePath) -> void:
	if tree.root.has_node("SceneTransition"):
		return
	var transition: CanvasLayer = load("res://scripts/scene_transition.gd").new()
	transition.name = "SceneTransition"
	tree.root.add_child(transition)
	transition._run(scene_path, spawn)


func _run(scene_path: String, spawn: NodePath) -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_freeze(get_tree().current_scene)
	_play_door()

	await create_tween().tween_property(shade, "color:a", 1.0, FADE).finished
	get_tree().change_scene_to_file(scene_path)
	await get_tree().scene_changed

	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player") as Node3D
	var marker := scene.get_node_or_null(spawn) as Node3D
	if player and marker:
		player.global_transform = marker.global_transform
	await create_tween().tween_property(shade, "color:a", 0.0, FADE).finished
	queue_free()


func _freeze(scene: Node) -> void:
	var player := scene.get_node_or_null("Player")
	if player:
		player.set_physics_process(false)
		player.set_process_unhandled_input(false)


func _play_door() -> void:
	var audio := AudioStreamPlayer.new()
	audio.stream = load(DOOR_SOUND)
	audio.bus = &"UI"
	add_child(audio)
	audio.play()
