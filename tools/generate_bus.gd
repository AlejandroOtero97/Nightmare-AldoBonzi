extends SceneTree
## Genera la carrocería del colectivo 56 (según la foto de Assets/colectivo_56)
## y su textura pixelada. Después de ejecutarlo hay que reimportar.
##   godot --headless --path . --script res://tools/generate_bus.gd
##
## Coordenadas del colectivo: frente en +Z, lado de las puertas en -X, suelo en 0.
## Textura: 48 píxeles por metro. El alfa guarda la luz interior (1 - alfa).

const PNG := "res://Assets/colectivo_56/bus_56_livery.png"
const MESH := "res://models/bus_56_body.res"
const PPM := 48.0
const TOP := 3.15  # Altura (m) que corresponde a la fila 0 de cada panel.

# Niveles de altura de la carrocería, y hasta dónde llegan frente y cola en cada uno.
const LEVELS := [0.38, 0.85, 1.45, 2.2, 2.62, 3.05]
const Z_FRONT := [5.22, 5.3, 5.29, 5.21, 5.15, 4.9]
const Z_REAR := [-5.2, -5.25, -5.25, -5.25, -5.22, -5.08]
const HALF_WIDTH := 1.25
const CHAMFER := 0.12

const RIGHT := Vector2i(0, 0)
const LEFT := Vector2i(0, 144)
const FRONT := Vector2i(0, 288)
const REAR := Vector2i(128, 288)
const ROOF_SWATCH := Vector2(264, 296)
const UNDER_SWATCH := Vector2(280, 296)

const WHITE := Color(0.86, 0.87, 0.85)
const SILVER := Color(0.66, 0.68, 0.68)
const GREEN := Color(0.02, 0.34, 0.19)
const DARK_GREEN := Color(0.015, 0.2, 0.12)
const BLACK := Color(0.045, 0.05, 0.055)
const FRAME := Color(0.13, 0.14, 0.15)
const GLASS := Color(0.07, 0.12, 0.14)
const YELLOW := Color(0.92, 0.72, 0.1)
const TEAL := Color(0.05, 0.3, 0.3)

const FONT := {
	"0": "01110 10001 10011 10101 11001 10001 01110",
	"1": "00100 01100 00100 00100 00100 00100 01110",
	"3": "11110 00001 00001 01110 00001 00001 11110",
	"4": "00010 00110 01010 10010 11111 00010 00010",
	"5": "11111 10000 11110 00001 00001 10001 01110",
	"6": "00110 01000 10000 11110 10001 10001 01110",
	"A": "01110 10001 10001 11111 10001 10001 10001",
	"C": "01110 10001 10000 10000 10000 10001 01110",
	"D": "11110 10001 10001 10001 10001 10001 11110",
	"E": "11111 10000 10000 11110 10000 10000 11111",
	"G": "01110 10001 10000 10111 10001 10001 01110",
	"I": "11111 00100 00100 00100 00100 00100 11111",
	"L": "10000 10000 10000 10000 10000 10000 11111",
	"M": "10001 11011 10101 10101 10001 10001 10001",
	"N": "10001 11001 10101 10101 10011 10001 10001",
	"O": "01110 10001 10001 10001 10001 10001 01110",
	"P": "11110 10001 10001 11110 10000 10000 10000",
	"R": "11110 10001 10001 11110 10100 10010 10001",
	"T": "11111 00100 00100 00100 00100 00100 00100",
	"V": "10001 10001 10001 10001 10001 01010 00100",
	".": "00000 00000 00000 00000 00000 01100 01100",
}

var image := Image.create(512, 512, false, Image.FORMAT_RGBA8)
var tool := SurfaceTool.new()


func _init() -> void:
	image.fill(WHITE)
	_paint_side(RIGHT, true)
	_paint_side(LEFT, false)
	_paint_front()
	_paint_rear()
	fill(256, 288, 16, 16, WHITE)
	fill(272, 288, 16, 16, BLACK)
	image.save_png(PNG)

	_build_mesh()
	DirAccess.make_dir_recursive_absolute("res://models")
	print("colectivo: ", error_string(ResourceSaver.save(tool.commit(), MESH)))
	quit()


# ------------------------------------------------------------------ pintura

func fill(x: int, y: int, w: int, h: int, color: Color) -> void:
	image.fill_rect(Rect2i(x, y, w, h), color)


func disc(cx: int, cy: int, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			if x * x + y * y <= radius * radius + radius / 2:
				image.set_pixel(cx + x, cy + y, color)


func text(x: int, y: int, value: String, color: Color, s := 1) -> void:
	for i in value.length():
		if not FONT.has(value[i]):
			continue
		var rows: PackedStringArray = FONT[value[i]].split(" ")
		for row in 7:
			for column in 5:
				if rows[row][column] == "1":
					fill(x + (i * 6 + column) * s, y + row * s, s, s, color)


# Vidrio con la luz del interior: más clara arriba, con respaldos y pasamanos.
func window(x: int, y: int, w: int, h: int, light := 0.55, seats := true) -> void:
	fill(x, y, w, h, FRAME)
	for py in range(1, h - 1):
		for px in range(1, w - 1):
			var t := float(py) / h
			var glow := light * (1.0 - t * 0.65)
			var color := GLASS.lerp(Color(0.16, 0.2, 0.2), maxf(0.0, 0.5 - t))
			if seats and t > 0.62 and (px % 13) > 3 and (px % 13) < 10:
				color = TEAL * 0.8
				glow = light * 0.12
			if px % 21 == 10 and t > 0.12:
				color = YELLOW * 0.55
				glow = light * 0.3
			# Reflejo diagonal.
			if (px + py) % 47 < 3:
				color = color.lightened(0.12)
			color.a = 1.0 - glow
			image.set_pixel(x + px, y + py, color)


func door(x: int, w: int) -> void:
	fill(x, 23, w, 115, BLACK)
	var leaf := (w - 6) / 2
	for i in 2:
		var lx := x + 2 + i * (leaf + 2)
		window(lx, 27, leaf, 48, 0.45, false)
		window(lx, 79, leaf, 46, 0.2, false)
	fill(x + w / 2 - 4, 58, 2, 34, YELLOW * 0.7)
	fill(x, 133, w, 5, SILVER * 0.6)


func wheel_arch(cx: int) -> void:
	for y in range(-33, 8):
		for x in range(-33, 34):
			var d := x * x + y * y
			if d <= 33 * 33 and 127 + y < 138:
				image.set_pixel(cx + x, 127 + y, BLACK if d <= 29 * 29 else DARK_GREEN)


# u: en el lado derecho crece hacia el frente; en el izquierdo, hacia la cola.
func _paint_side(at: Vector2i, doors: bool) -> void:
	var y := at.y
	fill(0, y, 504, 144, WHITE)
	fill(0, y + 6, 504, 2, SILVER)
	fill(0, y + 20, 504, 48, BLACK)
	fill(0, y + 97, 504, 2, SILVER)
	fill(0, y + 99, 504, 39, GREEN)
	fill(0, y + 133, 504, 5, DARK_GREEN)

	# Con la imagen de cada lado en su propia banda, las funciones de abajo
	# dibujan arriba y luego se copia.
	var band := image.get_region(Rect2i(0, y, 504, 144))
	var keep := image
	image = Image.create(512, 512, false, Image.FORMAT_RGBA8)
	image.blit_rect(band, Rect2i(0, 0, 504, 144), Vector2i.ZERO)

	var u := func(x: int, width: int) -> int: return x if doors else 504 - x - width
	var windows := [[6, 40], [50, 78], [204, 86], [296, 92], [458, 28]]
	if not doors:
		windows = [[6, 40], [50, 78], [132, 68], [204, 86], [296, 92], [392, 62], [458, 28]]
	for w in windows:
		var x: int = u.call(w[0], w[1])
		window(x, 24, w[1], 41)
		# Corredera superior.
		fill(x, 36, w[1], 1, FRAME)
		fill(x + w[1] / 2, 24, 1, 12, FRAME)
	window(u.call(490, 14), 24, 14, 56, 0.2, false)

	# Ruedas: la trasera en u=84 y la delantera en u=353 (desde la cola).
	for wheel in [84, 353]:
		wheel_arch(u.call(wheel, 1))
	if doors:
		door(138, 58)
		door(396, 58)

	# "56" grande con la franja amarilla y la avispa.
	var number: int = u.call(8, 36)
	text(number, 72, "56", GREEN, 3)
	fill(u.call(30, 38), 83, 38, 2, YELLOW)
	var bee: int = u.call(66, 14)
	disc(bee + 6, 82, 4, YELLOW)
	fill(bee + 4, 78, 2, 9, BLACK)
	fill(bee + 8, 79, 2, 7, BLACK)
	disc(bee + 4, 75, 2, SILVER)
	disc(bee + 12, 82, 2, BLACK)

	text(u.call(206, 84), 78, "T.LOPE DE VEGA", BLACK)
	text(u.call(234, 36), 69, "AGRALE", FRAME)
	# Cartel de reclamos.
	var plate: int = u.call(298, 44)
	fill(plate, 70, 44, 22, BLACK)
	fill(plate + 2, 72, 24, 18, WHITE)
	for line in 4:
		fill(plate + 4, 74 + line * 4, 20, 2, FRAME)
	text(plate + 30, 78, "56", WHITE)
	# Bandera y número de coche.
	var flag: int = u.call(352, 26)
	fill(flag, 72, 26, 5, Color(0.35, 0.62, 0.85))
	fill(flag, 82, 26, 5, Color(0.35, 0.62, 0.85))
	disc(flag + 13, 79, 1, YELLOW)
	text(u.call(350, 30), 89, "1034", GREEN)
	# Intermitente lateral y sticker de accesibilidad.
	fill(u.call(388, 5), 108, 5, 8, Color(0.95, 0.5, 0.05))
	fill(u.call(130, 6), 104, 6, 8, Color(0.1, 0.25, 0.7))

	keep.blit_rect(image, Rect2i(0, 0, 504, 144), Vector2i(0, y))
	image = keep


func _paint_front() -> void:
	var y := FRONT.y
	fill(0, y, 120, 144, SILVER.lightened(0.25))
	# Cartelera superior (el texto luminoso es una malla aparte).
	fill(4, y + 6, 112, 19, BLACK)
	fill(6, y + 9, 13, 13, Color(0.08, 0.22, 0.7))
	disc(12, y + 11, 1, WHITE)
	fill(11, y + 13, 2, 4, WHITE)
	fill(11, y + 16, 5, 2, WHITE)
	disc(11, y + 17, 3, WHITE)
	disc(11, y + 17, 2, Color(0.08, 0.22, 0.7))

	# Parabrisas panorámico partido, con marco negro redondeado.
	fill(4, y + 27, 112, 63, BLACK)
	fill(2, y + 30, 116, 57, BLACK)
	window(7, y + 30, 52, 53, 0.22, false)
	window(61, y + 30, 52, 53, 0.22, false)
	# Chofer, carteles en el vidrio y limpiaparabrisas.
	disc(86, y + 58, 6, Color(0.03, 0.04, 0.05, 1.0))
	fill(76, y + 64, 22, 14, Color(0.03, 0.04, 0.05, 1.0))
	fill(10, y + 70, 30, 11, WHITE * 0.75)
	for line in 2:
		fill(13, y + 72 + line * 4, 24, 2, BLACK)
	fill(48, y + 66, 10, 8, Color(0.1, 0.2, 0.75))
	for x in [30, 92]:
		for i in 22:
			image.set_pixel(x + i / 2, y + 82 - i, BLACK)
	# Logo de la empresa.
	disc(60, y + 86, 4, WHITE)
	disc(60, y + 86, 2, BLACK)

	fill(0, y + 90, 120, 21, SILVER.lightened(0.2))
	text(18, y + 92, "T.LOPE DE VEGA", BLACK)
	for x in [14, 29, 91, 106]:
		disc(x, y + 104, 6, BLACK)
		disc(x, y + 104, 4, SILVER)
	text(49, y + 101, "1034", BLACK)
	disc(5, y + 98, 3, Color(0.95, 0.5, 0.05))
	disc(115, y + 98, 3, Color(0.95, 0.5, 0.05))

	# Paragolpes verde con parrilla y patente.
	fill(0, y + 111, 120, 27, DARK_GREEN)
	fill(0, y + 111, 120, 3, GREEN)
	fill(28, y + 117, 64, 16, BLACK)
	for line in 4:
		fill(30, y + 119 + line * 4, 60, 1, SILVER * 0.55)
	fill(46, y + 122, 28, 9, BLACK.lightened(0.05))
	fill(49, y + 124, 22, 5, WHITE * 0.8)


func _paint_rear() -> void:
	var x := REAR.x
	var y := REAR.y
	fill(x, y, 120, 144, WHITE)
	fill(x + 4, y + 8, 112, 16, BLACK)
	text(x + 49, y + 9, "56", YELLOW, 2)
	fill(x, y + 26, 120, 42, BLACK)
	window(x + 10, y + 30, 100, 34, 0.35)
	text(x + 24, y + 74, "T.LOPE DE VEGA", BLACK)
	text(x + 48, y + 86, "1034", GREEN)
	fill(x, y + 97, 120, 41, GREEN)
	fill(x + 24, y + 101, 72, 26, BLACK)
	for line in 6:
		fill(x + 27, y + 103 + line * 4, 66, 2, FRAME)
	for side in [8, 104]:
		fill(x + side, y + 100, 8, 16, Color(0.7, 0.04, 0.03))
		fill(x + side, y + 118, 8, 6, Color(0.95, 0.5, 0.05))
	fill(x + 46, y + 129, 28, 8, WHITE * 0.8)


# ------------------------------------------------------------------- malla

# Contorno de la carrocería a la altura de un nivel. Cada punto: [posición, panel]
# donde panel es el del tramo que sale de él.
func ring(level: int) -> Array:
	var y: float = LEVELS[level]
	var front: float = Z_FRONT[level]
	var rear: float = Z_REAR[level]
	var w := HALF_WIDTH
	var c := CHAMFER
	var points := []
	var slices := 14
	for i in slices:
		points.append([Vector3(w, y, lerpf(rear + c, front - c, float(i) / slices)), "left"])
	points.append([Vector3(w, y, front - c), "front"])
	for i in 4:
		points.append([Vector3(lerpf(w - c, -w + c, i / 4.0), y, front), "front"])
	points.append([Vector3(-w + c, y, front), "front"])
	for i in slices:
		points.append([Vector3(-w, y, lerpf(front - c, rear + c, float(i) / slices)), "right"])
	points.append([Vector3(-w, y, rear + c), "rear"])
	for i in 4:
		points.append([Vector3(lerpf(-w + c, w - c, i / 4.0), y, rear), "rear"])
	points.append([Vector3(w - c, y, rear), "rear"])
	return points


func uv(panel: String, p: Vector3) -> Vector2:
	var row := (TOP - p.y) * PPM
	var pixel := Vector2.ZERO
	match panel:
		"right":
			pixel = Vector2(clampf((p.z + 5.25) * PPM, 0.5, 503.5), RIGHT.y + row)
		"left":
			pixel = Vector2(clampf((5.25 - p.z) * PPM, 0.5, 503.5), LEFT.y + row)
		"front":
			pixel = Vector2(clampf((p.x + HALF_WIDTH) * PPM, 0.5, 119.5), FRONT.y + row)
		"rear":
			pixel = Vector2(REAR.x + clampf((HALF_WIDTH - p.x) * PPM, 0.5, 119.5), REAR.y + row)
		"roof":
			pixel = ROOF_SWATCH
		"under":
			pixel = UNDER_SWATCH
	return pixel / 512.0


# Godot toma como cara visible la recorrida en sentido horario.
func triangle(points: Array, panel: String, outward: Vector3) -> void:
	var cross: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	if cross.length_squared() < 1e-9:
		return
	if cross.dot(outward) > 0.0:
		points = [points[0], points[2], points[1]]
		cross = -cross
	var normal := -cross.normalized()
	for p in points:
		tool.set_normal(normal)
		tool.set_uv(uv(panel, p))
		tool.add_vertex(p)


func _build_mesh() -> void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in LEVELS.size() - 1:
		var low := ring(level)
		var high := ring(level + 1)
		for i in low.size():
			var next := (i + 1) % low.size()
			var panel: String = low[i][1]
			var a: Vector3 = low[i][0]
			var b: Vector3 = low[next][0]
			var c: Vector3 = high[next][0]
			var d: Vector3 = high[i][0]
			var middle := (a + b + c + d) / 4.0
			var outward := Vector3(middle.x, 0.0, middle.z * 0.25)
			triangle([a, b, c], panel, outward)
			triangle([a, c, d], panel, outward)
	for cap in [[LEVELS.size() - 1, "roof", Vector3.UP], [0, "under", Vector3.DOWN]]:
		var outline := ring(cap[0])
		var center := Vector3(0.0, LEVELS[cap[0]] + (0.06 if cap[0] > 0 else 0.0), 0.0)
		for i in outline.size():
			triangle([center, outline[i][0], outline[(i + 1) % outline.size()][0]], cap[1], cap[2])
