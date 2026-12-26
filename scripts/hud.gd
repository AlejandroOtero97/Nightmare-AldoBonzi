extends CanvasLayer
## HUD de partida: vida, objetivo y aviso de interacción (se ocultan con
## GameSettings.show_hud), más los pensamientos del jugador, que van en su propia
## capa porque son parte del relato.

const BAR_WIDTH := 100.0
const OPENING_LINES := [
	"Player: \"I'm so tired I could pass out right here...\"",
	"Player: \"Well, I guess I have no choice but to head home.\"",
]

@export var chars_per_second := 32.0
@export var line_hold := 2.0
@export var opening_fade := 1.8

@onready var _fill: ColorRect = $Root/HealthFrame/Fill
@onready var _objective: Label = $Root/Objective
@onready var _prompt: Label = $Root/Prompt
@onready var _subtitle: Label = $Story/Subtitle
@onready var _shade: ColorRect = $Story/Shade
@onready var _status: Label = $Story/Status
@onready var _title: Label = $Story/Title
# Por ruta y no por nombre global: así el script compila también desde tools/.
@onready var _settings: Node = get_node("/root/GameSettings")

var _thought: Tween
var _opening: Tween


func _ready() -> void:
	visible = _settings.show_hud
	_settings.hud_visibility_changed.connect(set_visible)


func setup(player: Node) -> void:
	_objective.text = "OBJECTIVE: %s" % player.objective
	player.health_changed.connect(_on_health_changed)
	_on_health_changed(player.health, player.max_health)
	var story: Node = get_node("/root/InventoryManager")
	if story.intro_pending:
		story.intro_pending = false
		_play_opening()


func set_prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = not text.is_empty()


## Cambia el objetivo con un fundido.
func set_objective(text: String) -> void:
	var line := "OBJECTIVE: %s" % text
	if _objective.text == line:
		return
	_objective.text = line
	create_tween().tween_property(_objective, "modulate:a", 1.0, 0.8).from(0.0)


## Un pensamiento suelto: se escribe, se queda `hold` segundos y desaparece.
func think(line: String, hold := line_hold) -> void:
	if _thought:
		_thought.kill()
	_subtitle.text = line
	_subtitle.visible_characters = 0
	_subtitle.show()
	_thought = create_tween()
	_thought.tween_property(_subtitle, "visible_characters", line.length(), line.length() / chars_per_second).from(0)
	_thought.tween_interval(hold)
	_thought.tween_callback(_subtitle.hide)


## Una línea de diálogo que se queda hasta que se la reemplace o borre.
func say(line: String) -> void:
	think(line, 0.0)
	# Sin ocultarse sola: el tween termina en la escritura.
	_thought.kill()
	_thought = create_tween()
	_thought.tween_property(_subtitle, "visible_characters", line.length(), line.length() / chars_per_second).from(0)


func is_typing() -> bool:
	return _thought != null and _thought.is_running()


## Todavía suenan los pensamientos del comienzo.
func is_opening() -> bool:
	return _opening != null and _opening.is_running()


func finish_line() -> void:
	if _thought:
		_thought.kill()
	_subtitle.visible_characters = -1


func clear_line() -> void:
	if _thought:
		_thought.kill()
	_subtitle.hide()


## Fundido a negro (1) o de vuelta (0), por encima del HUD.
func fade(alpha: float, time: float) -> void:
	create_tween().tween_property(_shade, "color:a", alpha, time)


## Rótulo grande en el centro; vacío lo oculta.
func show_title(text: String) -> void:
	_title.text = text
	_title.visible = not text.is_empty()


## Aviso de espera sobre los subtítulos; vacío lo oculta.
func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


## Para el final: fuera el HUD y cualquier texto pendiente.
func end_story() -> void:
	if _thought:
		_thought.kill()
	_subtitle.hide()
	_status.hide()
	hide()


# Fundido desde negro, los dos pensamientos y, al final, el objetivo.
func _play_opening() -> void:
	_objective.modulate.a = 0.0
	_shade.color.a = 1.0
	var tween := create_tween()
	_opening = tween
	tween.tween_property(_shade, "color:a", 0.0, opening_fade)
	for line in OPENING_LINES:
		tween.tween_callback(func() -> void:
			_subtitle.text = line
			_subtitle.visible_characters = 0
			_subtitle.show())
		tween.tween_property(_subtitle, "visible_characters", line.length(), line.length() / chars_per_second).from(0)
		tween.tween_interval(line_hold)
	tween.tween_callback(_subtitle.hide)
	tween.tween_property(_objective, "modulate:a", 1.0, 1.2)


func _on_health_changed(value: int, maximum: int) -> void:
	_fill.size.x = BAR_WIDTH * value / maximum
