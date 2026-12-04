class_name AmbientPlayer
extends Node
## Ambiente sonoro de cada zona, generado por codigo (sin assets): un bucle
## de viento suave (ruido pardo filtrado) sobre un drone grave cuya altura
## depende del nombre de la zona. Se reproduce en bucle perfecto y se baja
## de volumen (duck) mientras hay un reto en pantalla.

const SR := 22050
const SECONDS := 6.0
const BASE_DB := -20.0
const DUCK_DB := -40.0   # igual que la banda: durante el minijuego casi nada

## Ambiente APAGADO por decision de playtest (29/11): el drone grave del
## bucle se percibe como un zumbido constante molesto. El fondo del juego
## queda vacio por el momento; para devolverle ambiente mas adelante basta
## con volver a true (o rediseñar el loop sin drone).
const AMBIENT_ENABLED := false

var _player: AudioStreamPlayer
var _streams: Dictionary = {}     # zone_name -> AudioStreamWAV
var _fade_tween: Tween


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -60.0
	add_child(_player)


## Cambia el ambiente a la música de `zone` (generado a demanda y cacheado).
func play_zone(zone: ZoneData) -> void:
	if not AMBIENT_ENABLED:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_player.stop()
		_player.volume_db = -60.0
		return
	if not _streams.has(zone.zone_name):
		_streams[zone.zone_name] = _make_loop(zone)
	_player.stop()
	_player.stream = _streams[zone.zone_name]
	_player.play()
	_fade_to(BASE_DB, 1.2)


## Sube o baja el volumen para no tapar el metronomo/notas de un reto.
func set_duck(duck: bool) -> void:
	_fade_to(DUCK_DB if duck else BASE_DB, 0.35)


func _fade_to(target_db: float, time: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_player.volume_db = _player.volume_db if is_inf(_player.volume_db) else maxf(_player.volume_db, -60.0)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_player, "volume_db", target_db, time)


## Bucle SECONDS con drone (fundamental + 2a harmonica), LFO lento y viento.
## Todas las frecuencias son multiplos de 1/SECONDS, asi cada periodo cierra
## en fase; el final se empalma con el inicio con un crossfade corto.
func _make_loop(zone: ZoneData) -> AudioStreamWAV:
	var frames := int(SECONDS * SR)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone.zone_name)

	# Eleccion deterministica de la altura del drone para cada zona.
	# Se redondea a periodos enteros para que el bucle cierre sin chasquido.
	var roots: Array[float] = [87.31, 98.0, 110.0, 130.81]   # Fa2 Sol2 La2 Do3
	var f0: float = roundf(roots[absi(hash(zone.zone_name)) % roots.size()] * SECONDS) / SECONDS

	var left := PackedFloat32Array()
	var brown := 0.0
	for i in frames:
		var t := float(i) / float(SR)
		# Ruido pardo (viento) integrado y suavizado.
		brown = clampf(brown * 0.985 + (rng.randf() * 2.0 - 1.0) * 0.02, -1.0, 1.0)
		var wind := brown * 2.2
		wind *= 0.6 + 0.4 * sin(TAU * t / SECONDS + 1.3)          # 1 respiracion por bucle
		var lfo := 0.85 + 0.15 * sin(TAU * 2.0 * t / SECONDS)     # 2 vibratos por bucle
		var drone := sin(TAU * f0 * t) * 0.5 + sin(TAU * f0 * 2.0 * t + 0.7) * 0.18
		drone *= lfo
		left.append(drone * 0.65 + wind * 0.35)

	# Crossfade de 50 ms: la cola se desvanece hacia la cabeza del bucle.
	var xf := int(0.05 * SR)
	for k in xf:
		var a := float(k + 1) / float(xf)
		var i := frames - xf + k
		left[i] = left[i] * (1.0 - a) + left[k] * a

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var value := int(clampf(left[i], -1.0, 1.0) * 24000.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames - 1
	return wav
