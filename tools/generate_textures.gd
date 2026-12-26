extends SceneTree
## Genera las texturas pixeladas del juego (semilla fija, resultado repetible):
##   godot --headless --path . --script res://tools/generate_textures.gd

const SKY_W := 1024
const SKY_H := 512
# Posición de la luna: azimut desde -Z hacia +X, y elevación (grados).
# Debe coincidir con la luz "Moon" de tools/build_night_street.gd.
const MOON_AZIMUTH := 10.0
const MOON_ELEVATION := 27.0
const MOON_RADIUS := 3.2
const ZENITH := Color(0.008, 0.012, 0.035)
const HORIZON := Color(0.07, 0.085, 0.13)
# Trama ordenada 4x4: degradados con pocos colores, al estilo PS1.
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 1999
	_sky().save_png("res://Assets/sky_night_psx.png")
	_noise_tile([Color("1c2a17"), Color("24361c"), Color("2e4322"), Color("3a4f28")]).save_png("res://Assets/grass_psx.png")
	_noise_tile([Color("2b231c"), Color("382d22"), Color("453729"), Color("514231")]).save_png("res://Assets/dirt_psx.png")
	quit()


func _direction(azimuth: float, elevation: float) -> Vector3:
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), -cos(azimuth) * cos(elevation))


func _sky() -> Image:
	var image := Image.create(SKY_W, SKY_H, false, Image.FORMAT_RGB8)
	var moon := _direction(deg_to_rad(MOON_AZIMUTH), deg_to_rad(MOON_ELEVATION))
	var right := moon.cross(Vector3.UP).normalized()
	var up := right.cross(moon)
	var radius := deg_to_rad(MOON_RADIUS)

	for y in SKY_H:
		var elevation := PI * 0.5 - (y + 0.5) / SKY_H * PI
		var height := clampf(elevation / (PI * 0.5), 0.0, 1.0)
		var base := HORIZON.lerp(ZENITH, pow(height, 0.55))
		for x in SKY_W:
			# Misma convención que PanoramaSkyMaterial: u = 0 mira a -Z.
			var dir := _direction((x + 0.5) / SKY_W * TAU, elevation)
			var angle := dir.angle_to(moon)
			var color := base
			if angle < radius * 5.0:
				color = color.lerp(Color(0.22, 0.26, 0.38), pow(1.0 - angle / (radius * 5.0), 2.0))
			var dither: float = (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5) / 40.0
			color = Color(
				snappedf(color.r + dither, 1.0 / 48.0),
				snappedf(color.g + dither, 1.0 / 48.0),
				snappedf(color.b + dither, 1.0 / 48.0))
			if angle < radius * 1.3:
				var local := Vector2(dir.dot(right), dir.dot(up)) / sin(radius)
				color = _moon_pixel(local, color)
			image.set_pixel(x, y, color)

	_stars(image, moon, radius)
	return image


## Luna facetada: contorno poligonal, caras planas y algunos cráteres.
func _moon_pixel(p: Vector2, background: Color) -> Color:
	var sides := 14.0
	var slice := TAU / sides
	var edge := cos(slice * 0.5) / cos(fposmod(p.angle(), slice) - slice * 0.5)
	if p.length() > edge:
		return background
	var ring := 0 if p.length() < 0.45 else 1
	var facet := int(floor(fposmod(p.angle() + ring * 0.3, TAU) / (TAU / 7.0)))
	var normal := Vector3.BACK
	if ring == 1:
		var mid := facet * TAU / 7.0 + TAU / 14.0 - 0.3
		normal = Vector3(cos(mid) * 0.75, sin(mid) * 0.75, 0.66).normalized()
	var light := clampf(normal.dot(Vector3(-0.55, 0.45, 0.7).normalized()), 0.0, 1.0)
	var color := Color(0.45, 0.47, 0.55).lerp(Color(0.95, 0.93, 0.82), snappedf(light, 0.2))
	for crater in [Vector3(-0.3, 0.2, 0.2), Vector3(0.25, -0.3, 0.16), Vector3(0.35, 0.38, 0.11), Vector3(-0.15, -0.45, 0.09)]:
		if p.distance_to(Vector2(crater.x, crater.y)) < crater.z:
			color = color.darkened(0.22)
	return color


func _stars(image: Image, moon: Vector3, moon_radius: float) -> void:
	var placed := 0
	while placed < 900:
		# Distribución uniforme en el hemisferio, sin acumulación en el cénit.
		var elevation := asin(rng.randf_range(0.05, 1.0))
		var azimuth := rng.randf() * TAU
		if _direction(azimuth, elevation).angle_to(moon) < moon_radius * 2.5:
			continue
		placed += 1
		var x := int(azimuth / TAU * SKY_W) % SKY_W
		var y := int((0.5 - elevation / PI) * SKY_H)
		var brightness := pow(rng.randf(), 3.0) * 0.75 + 0.25
		var tint: Color = [Color.WHITE, Color(0.75, 0.83, 1.0), Color(1.0, 0.9, 0.75)][rng.randi() % 3]
		var star := image.get_pixel(x, y).lerp(tint, brightness)
		image.set_pixel(x, y, star)
		# Las más brillantes, en forma de cruz.
		if brightness > 0.93:
			for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var px: int = posmod(x + offset.x, SKY_W)
				var py: int = clampi(y + offset.y, 0, SKY_H - 1)
				image.set_pixel(px, py, image.get_pixel(px, py).lerp(tint, 0.45))


func _noise_tile(palette: Array) -> Image:
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			image.set_pixel(x, y, palette[rng.randi() % palette.size()])
	return image
