extends Node3D
## La noche en casa, paso a paso: calentar comida, comer, ver el noticiero,
## acostarse, despertar de un piedrazo y leer la amenaza. El paso se guarda en
## InventoryManager, así que sobrevive a salir a la calle y volver. La escena la
## arma tools/build_house_interior.gd.

enum Step { HEAT, EAT, WATCH, SLEEP, CHECK }

const DEMO_END := preload("res://scenes/demo_end.tscn")
const SHATTER := preload("res://Assets/Sounds/window_shatter.wav")
const SLIDES := [
	preload("res://Assets/tv_slides/tv_slide_1.png"),
	preload("res://Assets/tv_slides/tv_slide_2.png"),
	preload("res://Assets/tv_slides/tv_slide_3.png"),
]
## [diapositiva, línea]
const NEWS := [
	[0, "TV: \"We interrupt late-night programming with an urgent local bulletin.\""],
	[1, "TV: \"Authorities confirm a dangerous suspect linked to multiple disappearances is still on the loose in the southern district.\""],
	[2, "TV: \"Witnesses describe a figure wandering dark residential streets late at night. Police urge residents to lock all doors and windows.\""],
	[0, "TV: \"Anyone with information is asked to contact the local precinct immediately. Stay safe.\""],
]
const OBJECTIVES := {
	Step.HEAT: "Heat up some food in the microwave",
	Step.EAT: "Heat up some food in the microwave",
	Step.WATCH: "Sit down and watch TV for a bit",
	Step.SLEEP: "Go to bed",
	Step.CHECK: "Check the kitchen",
}

## Segundos que tarda el microondas.
@export var heat_time := 2.0
## Segundos en sentarse y en levantarse.
@export var sit_time := 0.9
## Campo de visión sentado frente a la tele.
@export var watch_fov := 27.0

@export_group("La madrugada")
## Fundido a negro al acostarse.
@export var blackout_time := 1.2
## Segundos en negro y en silencio antes del cartel.
@export var night_silence := 2.0
## Segundos con la hora en pantalla antes del piedrazo, y después de él.
@export var title_time := 2.2
@export var after_crash := 0.5
@export var wake_fade := 1.0
## Segundos que tarda en incorporarse y ponerse de pie.
@export var rise_time := 2.4

@onready var _microwave: Area3D = $Microwave
@onready var _sofa: Area3D = $Sofa
@onready var _bed: Area3D = $Bed
@onready var _note: Area3D = $ThreatNote
@onready var _oven_light: OmniLight3D = $OvenLight
@onready var _screen: MeshInstance3D = $TvScreen
@onready var _tv_light: OmniLight3D = $TvLight
@onready var _seat: Marker3D = $Seat
@onready var _nightstand: Area3D = $Nightstand
@onready var _wardrobe: Area3D = $Wardrobe
@onready var _corner: Camera3D = $CornerCamera
@onready var _actor: Node3D = $WakeActor
@onready var _wake_light: OmniLight3D = $WakeLight
@onready var _wake: Marker3D = $WakeSpot
@onready var _camera: Camera3D = $SeatCamera
@onready var _story: Node = get_node("/root/InventoryManager")
@onready var _audio: Node = get_node("/root/UiAudio")

var _player: CharacterBody3D
var _eyes: Camera3D
var _hud: Node
var _tv_energy := 0.0
# Línea del noticiero en curso; -1 cuando no se está mirando.
var _news := -1


func _ready() -> void:
	_microwave.used.connect(_on_microwave)
	_sofa.used.connect(_watch_tv)
	_bed.used.connect(_go_to_sleep)
	_note.closed.connect(_on_threat_read)
	_nightstand.used.connect(_store_gun)
	_wardrobe.used.connect(_change_clothes)
	_tv_energy = _tv_light.light_energy
	# Diferido: el jugador y su HUD preparan lo suyo primero.
	_start.call_deferred()


func _process(_delta: float) -> void:
	if _tv_light.visible:
		var level := 1.0 if _news >= 0 else 0.45
		_tv_light.light_energy = _tv_energy * level * randf_range(0.75, 1.12)


# El jugador está sin control: aquí se leen los clics del noticiero.
func _unhandled_input(event: InputEvent) -> void:
	if _news < 0:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not click and not event.is_action_pressed("ui_accept"):
		return
	get_viewport().set_input_as_handled()
	if _hud.is_typing():
		_hud.finish_line()
	elif _news + 1 < NEWS.size():
		_show_news(_news + 1)
	else:
		_end_news()


func _start() -> void:
	_player = get_node("../Player")
	_eyes = _player.get_node("Head/Camera3D")
	_hud = _player.get_node("Hud")
	var step: int = _story.routine_step
	_set_window(step >= Step.CHECK)
	if step >= Step.SLEEP:
		_set_tv(true)
	_apply_step()
	if step == Step.HEAT:
		_hud.think("Player: \"I'm starving... I should heat something up in the microwave.\"")


func _apply_step() -> void:
	var step: int = _story.routine_step
	_hud.set_objective(OBJECTIVES[step])
	_microwave.set_active(step <= Step.EAT, "[E] Heat up food" if step == Step.HEAT else "[E] Eat food")
	_sofa.set_active(step == Step.WATCH, "[E] Sit and watch TV")
	_bed.set_active(step == Step.SLEEP, "[E] Go to sleep")
	_note.collision_layer = 2 if step == Step.CHECK else 0
	_nightstand.set_active(step <= Step.SLEEP and not _story.gun_stored, "[E] Put your gun away")
	_wardrobe.set_active(step <= Step.SLEEP and not _story.changed_clothes, "[E] Change clothes")


func _advance(step: Step) -> void:
	_story.routine_step = step
	_apply_step()


func _on_microwave() -> void:
	if _story.routine_step == Step.EAT:
		_hud.think("Player: \"That's better.\"")
		_advance(Step.WATCH)
		return
	_microwave.set_active(false)
	_audio.play("microwave")
	_oven_light.show()
	_hud.set_status("Heating up food...")
	var tween := create_tween()
	tween.tween_interval(heat_time)
	tween.tween_callback(func() -> void:
		_oven_light.hide()
		_hud.set_status("")
		_audio.play("microwave")
		_advance(Step.EAT))


# ---------------------------------------------------------- antes de dormir

func _store_gun() -> void:
	_story.gun_stored = true
	_nightstand.set_active(false)
	_audio.play("drawer")
	_hud.think("Player: \"Gun goes in the drawer. I'm not sleeping with it.\"")


func _change_clothes() -> void:
	_story.changed_clothes = true
	_wardrobe.set_active(false)
	_lock_player()
	var tween := create_tween()
	tween.tween_callback(func() -> void: _hud.fade(1.0, 0.35))
	tween.tween_interval(0.35)
	tween.tween_callback(_audio.play.bind("clothes"))
	tween.tween_interval(1.1)
	tween.tween_callback(func() -> void: _hud.fade(0.0, 0.35))
	tween.tween_interval(0.35)
	tween.tween_callback(func() -> void:
		_unlock_player()
		_hud.think("Player: \"Finally out of that uniform.\""))


# ---------------------------------------------------------------- noticiero

func _watch_tv() -> void:
	_sofa.set_active(false)
	_player.set_frozen(true)
	# Una cámara propia viaja de los ojos del jugador al sillón y vuelve.
	_camera.fov = _eyes.fov
	_camera.global_transform = _eyes.global_transform
	_camera.make_current()

	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_method(_move_camera.bind(_eyes.global_transform, _seat.global_transform), 0.0, 1.0, sit_time)
	tween.tween_property(_camera, "fov", watch_fov, sit_time)
	tween.chain().tween_callback(func() -> void:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_audio.play("news")
		_set_tv(true)
		_show_news(0))


func _show_news(index: int) -> void:
	_news = index
	_show_slide(NEWS[index][0])
	_hud.say(NEWS[index][1])
	_hud.set_status("[Click to continue]")


# Cambia de diapositiva con un golpe de estática entre medio.
func _show_slide(index: int) -> void:
	var material: ShaderMaterial = _screen.mesh.surface_get_material(0)
	material.set_shader_parameter("slide", SLIDES[index])
	material.set_shader_parameter("slide_mix", 0.0)
	var tween := create_tween()
	tween.tween_interval(0.14)
	tween.tween_callback(func() -> void:
		if _news >= 0:
			material.set_shader_parameter("slide_mix", 1.0))


func _end_news() -> void:
	_news = -1
	_hud.clear_line()
	_hud.set_status("")
	# Dentro del clic: en Web solo así se puede volver a capturar el cursor.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_tv(true)

	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_method(_move_camera.bind(_seat.global_transform, _eyes.global_transform), 0.0, 1.0, sit_time)
	tween.tween_property(_camera, "fov", _eyes.fov, sit_time)
	tween.chain().tween_callback(func() -> void:
		_eyes.make_current()
		_player.set_frozen(false)
		_hud.think("Player: \"Damn it... that's the same case we've been tracking all week. I need some sleep first.\"", 3.0)
		_advance(Step.SLEEP))


func _move_camera(weight: float, from: Transform3D, to: Transform3D) -> void:
	_camera.global_transform = from.interpolate_with(to, weight)


# Encendida queda en estática tenue; el noticiero la sube.
func _set_tv(on: bool) -> void:
	var material: ShaderMaterial = _screen.mesh.surface_get_material(0)
	material.set_shader_parameter("slide_mix", 0.0)
	material.set_shader_parameter("brightness", 1.0 if _news >= 0 else 0.55)
	_screen.visible = on
	_tv_light.visible = on


# ------------------------------------------------------------- la madrugada

func _go_to_sleep() -> void:
	_bed.set_active(false)
	_nightstand.set_active(false)
	_wardrobe.set_active(false)
	_lock_player()
	_set_tv(false)
	_hud.clear_line()
	var sounds := get_node("../Ambience").get_children().filter(
		func(n: Node) -> bool: return n is AudioStreamPlayer or n is AudioStreamPlayer3D)
	var volumes := sounds.map(func(n: Node) -> float: return n.volume_db)
	_hud.fade(1.0, blackout_time)
	for sound in sounds:
		create_tween().tween_property(sound, "volume_db", -60.0, blackout_time)

	var tween := create_tween()
	tween.tween_interval(blackout_time)
	tween.tween_callback(func() -> void:
		# Ya en negro: sin HUD, el jugador queda de pie junto a la cama y la
		# vista pasa a la esquina (desde ahí se escucha el piedrazo).
		_hud.get_node("Root").hide()
		_player.global_transform = _wake.global_transform
		_player.get_node("Head").rotation.x = 0.0
		_actor.pose(0.0)
		_actor.show()
		_wake_light.show()
		_corner.make_current())
	tween.tween_interval(night_silence)
	tween.tween_callback(_hud.show_title.bind("03:30 AM"))
	tween.tween_interval(title_time)
	tween.tween_callback(_break_window)
	tween.tween_interval(after_crash)
	tween.tween_callback(func() -> void:
		_hud.show_title("")
		_audio.play("gasp")
		_hud.fade(0.0, wake_fade)
		for i in sounds.size():
			create_tween().tween_property(sounds[i], "volume_db", volumes[i], 4.0))
	# Plano fijo: se queda un momento acostado y se levanta despacio.
	tween.tween_interval(wake_fade * 0.6)
	tween.tween_method(_actor.pose, 0.0, 1.0, rise_time)
	tween.tween_interval(0.6)
	# Un parpadeo a negro y de vuelta a sus ojos.
	tween.tween_callback(_hud.fade.bind(1.0, 0.25))
	tween.tween_interval(0.3)
	tween.tween_callback(func() -> void:
		_actor.hide()
		_wake_light.hide()
		_eyes.make_current()
		_hud.get_node("Root").show()
		_hud.fade(0.0, 0.45))
	tween.tween_interval(0.45)
	tween.tween_callback(func() -> void:
		_unlock_player()
		_hud.think("Player: \"What the hell was that?! Came from the kitchen...\"", 3.0)
		_advance(Step.CHECK))

# El piedrazo suena desde la ventana de la cocina.
func _break_window() -> void:
	_set_window(true)
	var player := AudioStreamPlayer3D.new()
	player.stream = SHATTER
	player.bus = &"UI"
	# Tiene que sacudir: fuerte también desde el dormitorio.
	player.unit_size = 30.0
	player.max_db = 3.0
	player.volume_db = 3.0
	add_child(player)
	player.global_position = $WindowBroken.global_position
	player.finished.connect(player.queue_free)
	player.play()


func _set_window(broken: bool) -> void:
	$WindowIntact.visible = not broken
	$WindowBroken.visible = broken
	$Debris.visible = broken
	# Capa 3: solo la ve el rayo de los pasos.
	$GlassFloor.collision_layer = 4 if broken else 0


func _on_threat_read() -> void:
	if _story.routine_step != Step.CHECK:
		return
	_note.collision_layer = 0
	_lock_player()
	var tween := create_tween()
	tween.tween_interval(1.5)
	tween.tween_callback(func() -> void: _hud.think("Player: \"They know where I live...\"", 2.5))
	tween.tween_interval(2.8)
	tween.tween_callback(func() -> void:
		_hud.end_story()
		add_child(DEMO_END.instantiate()))


# Sin control, sin inventario y sin pausa (en Web saltaría al soltar el cursor).
func _lock_player() -> void:
	_player.set_frozen(true)
	_player.get_node("PauseMenu").process_mode = Node.PROCESS_MODE_DISABLED


func _unlock_player() -> void:
	_player.set_frozen(false)
	_player.get_node("PauseMenu").process_mode = Node.PROCESS_MODE_INHERIT
