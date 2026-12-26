extends SceneTree
## Recorta las pistas con muchas pisadas de Assets/Sounds en archivos de una sola:
##   godot --headless --path . --script res://tools/slice_footsteps.gd
## Salida: Assets/Sounds/footsteps/<superficie>_NN.wav (mono, 16 bits, normalizados).

const SOUNDS := "res://Assets/Sounds/"
const OUTPUT := "res://Assets/Sounds/footsteps/"
const SOURCES := {
	"stone": "784301__securesubset__footsteps-on-stone-variations.wav",
	"grass": "813621__securesubset__footsteps-dirt-grass-ground-nature.wav",
	"metal": "813620__securesubset__footsteps-metal-car-plane-sheet-boat.wav",
}
const MAX_SLICES := 8
const WINDOW := 0.01       # s por ventana de energía
const MIN_GAP := 0.25      # s mínimos entre dos pisadas
const MAX_LENGTH := 0.45   # s por recorte
const PRE_ROLL := 0.012


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for surface in SOURCES:
		_slice(surface, SOUNDS + SOURCES[surface])
	quit()


func _slice(surface: String, path: String) -> void:
	var wav := _read_wav(path)
	if wav.is_empty():
		push_error("No se pudo leer " + path)
		return
	var samples: PackedFloat32Array = wav.samples
	var rate: int = wav.rate
	var window := int(rate * WINDOW)
	var energy := PackedFloat32Array()
	var loudest := 0.0
	for start in range(0, samples.size() - window, window):
		var sum := 0.0
		for i in range(start, start + window):
			sum += samples[i] * samples[i]
		energy.append(sqrt(sum / window))
		loudest = maxf(loudest, energy[-1])

	# Un ataque es una subida por encima del umbral, separada de la anterior.
	var onsets: Array[int] = []
	var threshold := loudest * 0.18
	var gap := int(MIN_GAP / WINDOW)
	for i in range(1, energy.size()):
		if energy[i] > threshold and energy[i - 1] <= threshold and (onsets.is_empty() or i - onsets[-1] >= gap):
			onsets.append(i)

	var saved := 0
	for n in onsets.size():
		if saved == MAX_SLICES:
			break
		var from := maxi(0, onsets[n] * window - int(PRE_ROLL * rate))
		var to := mini(samples.size(), from + int(MAX_LENGTH * rate))
		if n + 1 < onsets.size():
			to = mini(to, onsets[n + 1] * window - int(PRE_ROLL * rate))
		if to - from < rate * 0.1:
			continue
		saved += 1
		_write_wav(OUTPUT + "%s_%02d.wav" % [surface, saved], samples.slice(from, to), rate)
	print("%s: %d ataques detectados, %d recortes (%.1f s, %d Hz)" % [surface, onsets.size(), saved, samples.size() / float(rate), rate])


# Lee un WAV PCM (16/24/32 bits o float) y lo mezcla a mono.
func _read_wav(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_buffer(4).get_string_from_ascii() != "RIFF":
		return {}
	file.seek(12)
	var format := 1
	var channels := 1
	var rate := 44100
	var bits := 16
	while file.get_position() + 8 <= file.get_length():
		var id := file.get_buffer(4).get_string_from_ascii()
		var size := file.get_32()
		var next := file.get_position() + size + (size % 2)
		if id == "fmt ":
			format = file.get_16()
			channels = file.get_16()
			rate = file.get_32()
			file.get_32()
			file.get_16()
			bits = file.get_16()
			if format == 0xFFFE:  # WAVE_FORMAT_EXTENSIBLE
				file.get_32()
				file.get_32()
				format = file.get_16()
		elif id == "data":
			var data := file.get_buffer(size)
			var width := bits / 8
			var frames := data.size() / (width * channels)
			var samples := PackedFloat32Array()
			samples.resize(frames)
			for f in frames:
				var sum := 0.0
				for c in channels:
					var at := (f * channels + c) * width
					if format == 3:
						sum += data.decode_float(at)
					elif bits == 16:
						sum += data.decode_s16(at) / 32768.0
					elif bits == 24:
						var value := data[at] | (data[at + 1] << 8) | (data[at + 2] << 16)
						sum += (value - 0x1000000 if value & 0x800000 else value) / 8388608.0
					else:
						sum += data.decode_s32(at) / 2147483648.0
				samples[f] = sum / channels
			return {"samples": samples, "rate": rate}
		file.seek(next)
	return {}


func _write_wav(path: String, samples: PackedFloat32Array, rate: int) -> void:
	var peak := 0.001
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := 0.7 / peak
	var fade_in := int(rate * 0.004)
	var fade_out := int(rate * 0.05)
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var fade := minf(1.0, minf(i / float(fade_in), (samples.size() - 1 - i) / float(fade_out)))
		data.encode_s16(i * 2, int(samples[i] * gain * fade * 32767.0))

	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data.size())
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(rate)
	file.store_32(rate * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data.size())
	file.store_buffer(data)
