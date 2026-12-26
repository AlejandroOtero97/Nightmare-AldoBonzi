extends Node
## Autoload UiAudio: sonidos de menú y recolección en el bus "UI". Se conecta
## solo a cada botón que entra en el árbol. Un botón con meta "ui_sound" =
## "cancel" suena a volver atrás.

const SOUNDS := {
	"hover": "res://Assets/Sounds/ui_hover.wav",
	"confirm": "res://Assets/Sounds/ui_confirm.wav",
	"cancel": "res://Assets/Sounds/ui_cancel.wav",
	"pickup": "res://Assets/Sounds/item_pickup.wav",
	"type": "res://Assets/Sounds/typewriter_tick.wav",
	"flashlight": "res://Assets/Sounds/flashlight_toggle.wav",
	"paper": "res://Assets/Sounds/paper_rustle.wav",
	"news": "res://Assets/Sounds/tv_news_jingle.wav",
	"gasp": "res://Assets/Sounds/gasp_wake.wav",
	"microwave": "res://Assets/Sounds/microwave_beep.wav",
	"drawer": "res://Assets/Sounds/drawer_slide.wav",
	"clothes": "res://Assets/Sounds/clothes_rustle.wav",
}

var _players := {}


func _ready() -> void:
	# Los menús suenan con el juego en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = load(SOUNDS[key])
		player.bus = &"UI"
		add_child(player)
		_players[key] = player
	get_tree().node_added.connect(_on_node_added)


func play(key: String, pitch := 1.0) -> void:
	_players[key].pitch_scale = pitch
	_players[key].play()


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.mouse_entered.connect(_on_hover.bind(node))
		node.pressed.connect(_on_pressed.bind(node))
	elif node is TabContainer:
		node.tab_hovered.connect(func(_tab: int) -> void: play("hover"))
		node.tab_clicked.connect(func(_tab: int) -> void: play("confirm"))


func _on_hover(button: BaseButton) -> void:
	if not button.disabled:
		play("hover")


func _on_pressed(button: BaseButton) -> void:
	play(button.get_meta("ui_sound", "confirm"))
