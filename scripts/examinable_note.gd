extends Area3D
## Documento o cartel que se lee de cerca y no va al inventario. El jugador lo
## detecta por la capa 2; E lo abre en una hoja (note_viewer.gd).

signal opened
signal closed

const VIEWER := preload("res://scripts/note_viewer.gd")
const GLINT := preload("res://scripts/glint.gd")

## Sin título, la hoja va sin encabezado y el aviso dice solo "Read note".
@export var title := "Note"
@export_multiline var text := ""
## Con destello, como un ítem.
@export var glint := false
@export var glint_offset := Vector3(0.0, 0.06, 0.0)

var prompt: String:
	get:
		return "[E] Read %s" % ("note" if title.is_empty() else title)


func _ready() -> void:
	if glint:
		var spark := GLINT.new()
		spark.position = glint_offset
		add_child(spark)


func interact(_player: Node) -> void:
	get_node("/root/UiAudio").play("paper")
	var viewer: CanvasLayer = VIEWER.new()
	viewer.title = title
	viewer.text = text
	viewer.tree_exited.connect(closed.emit)
	get_tree().current_scene.add_child(viewer)
	opened.emit()
