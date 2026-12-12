class_name NoteAudioPlayer
extends Node
## Reproduce cualquier nota (Do4..Do5 por defecto, ampliable por el teclado).
## Por defecto sintetiza una cuerda pulsada tipo "lira de bardo" (fundamental
## + armonicos 2o/3o que se apagan antes) con AudioStreamGenerator: suena
## identica en todas las octavas, sin depender de assets externos.
## El timbre (lira / flauta / campana) elige el perfil de armonicos y envolvente
## de las voces sintetizadas; cada zona del mundo usa el suyo (set_timbre).
## Si prefer_sample_files = true, usa primero res://assets/audio/notes/<Nota>.

signal note_played(midi: int, note_name: String)

enum Waveform { SINE, TRIANGLE }

const SAMPLE_RATE := 44100
const FILE_DIR := "res://assets/audio/notes/"
const FILE_EXTS: Array[String] = [".wav", ".ogg", ".mp3"]
const TABLE_SIZE := 2048
const DEFAULT_TIMBRE := "lira"

## Perfiles de timbre: envolvente (attack en segundos y decay en 1/s) mas la
## lista de armonicos (ratio respecto al fundamental, amplitud y velocidad a la
## que se apagan). "campana" usa ratios levemente inarmonicos (2.02, 3.06...).
const TIMBRE_PROFILES: Dictionary = {
	"lira": {
		"attack": 0.006,
		"decay": 1.8,
		"harmonics": [
			{"ratio": 2.0, "amp": 0.34, "decay": 3.4},
			{"ratio": 3.0, "amp": 0.14, "decay": 5.5},
		],
	},
	"flauta": {
		"attack": 0.035,
		"decay": 3.6,
		"harmonics": [
			{"ratio": 2.0, "amp": 0.07, "decay": 7.0},
		],
	},
	"campana": {
		"attack": 0.003,
		"decay": 0.5,
		"harmonics": [
			{"ratio": 2.02, "amp": 0.3, "decay": 1.0},
			{"ratio": 3.06, "amp": 0.17, "decay": 1.3},
			{"ratio": 4.21, "amp": 0.08, "decay": 1.7},
		],
	},
	"arpa": {
		# Arpa pulsada: armonicos suaves y cola corta. Los retos de oido
		# (arpegios/escalas) la usan para que una nota no "ensucie" a la
		# siguiente: con 0.71 s entre notas la cola queda bajo 0.1.
		"attack": 0.004,
		"decay": 3.2,
		"harmonics": [
			{"ratio": 2.0, "amp": 0.18, "decay": 4.5},
			{"ratio": 3.0, "amp": 0.08, "decay": 6.0},
		],
	},
}

@export var waveform: Waveform = Waveform.SINE
@export var default_volume_db: float = -4.0  # los WAV horneados puntean a 0.5
@export var note_duration: float = 0.9
@export var prefer_sample_files: bool = true  # usa notes/<timbre>/<Nota>.wav horneados y verificados

var _generator := AudioStreamGenerator.new()
var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _file_player: AudioStreamPlayer
var _file_streams: Dictionary = {}     # midi -> AudioStream (null si no hay archivo)
var _voices: Array[Dictionary] = []    # notas sintetizadas activas
var _sine_table := PackedFloat32Array()
var _tap_stream: AudioStreamWAV
var _tap_player: AudioStreamPlayer
var _last_usec := 0
var dbg_dropped := 0     # medicion: frames que el buffer no alcanzo (micro-cortes)
var dbg_generated := 0   # medicion: frames efectivamente emitidos por el sintetizador
var dbg_notes_played := 0  # medicion: notas realmente reproducidas
var dbg_taps_played := 0   # medicion: taps de percusion realmente reproducidos
var _scheduled: Array[SceneTreeTimer] = []  # timers de secuencias activas
var _prog_gen := 0  # generacion: invalida notas programadas antes de sonar
var _timbre: String = DEFAULT_TIMBRE   # timbre activo de la sintesis
var _profile: Dictionary = TIMBRE_PROFILES[DEFAULT_TIMBRE]  # armonicos/envolvente del timbre


func _ready() -> void:
	for i in TABLE_SIZE:
		_sine_table.append(sin(TAU * float(i) / float(TABLE_SIZE)))
	_generator.mix_rate = SAMPLE_RATE
	_player = AudioStreamPlayer.new()
	_player.stream = _generator
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback()
	_last_usec = Time.get_ticks_usec()

	_file_player = AudioStreamPlayer.new()
	_file_player.max_polyphony = 8
	add_child(_file_player)

	_tap_stream = _build_tap()
	_tap_player = AudioStreamPlayer.new()
	_tap_player.max_polyphony = 6
	add_child(_tap_player)


## ------------------------------------------------------------------ timbres

## Elige el timbre de la sintesis ("lira", "flauta" o "campana"). Devuelve false
## (y mantiene el timbre anterior) si el nombre no existe en TIMBRE_PROFILES.
## Afecta a las notas que se creen a partir de ahora; las ya sonadas terminan
## con el perfil con el que empezaron.
func set_timbre(timbre: String) -> bool:
	if not TIMBRE_PROFILES.has(timbre):
		push_warning("Timbre invalido: '%s' (se mantiene '%s'). Validos: lira, flauta, campana, arpa." % [timbre, _timbre])
		return false
	_timbre = timbre
	_profile = TIMBRE_PROFILES[timbre]
	return true


## Timbre activo de la sintesis.
func get_timbre() -> String:
	return _timbre


## Reproduce una nota por su nombre latino. Devuelve false si es invalida.
func play_note_name(note_name: String, duration_sec: float = -1.0, volume_db: float = -99.0) -> bool:
	var midi := NoteData.to_midi(note_name)
	if midi < 0:
		push_warning("Nombre de nota invalido: '%s'." % note_name)
		return false
	return play_midi(midi, duration_sec, volume_db)


## Reproduce por indice MIDI (60 = Do4). Usa archivo o sintesis.
func play_midi(midi: int, duration_sec: float = -1.0, volume_db: float = -99.0) -> bool:
	if midi < 0:
		return false
	var duration := note_duration if duration_sec < 0.0 else duration_sec
	var vol_db := default_volume_db if volume_db < -90.0 else volume_db
	var stream := _get_file_stream(midi)
	if stream != null:
		_file_player.stream = stream
		_file_player.volume_db = vol_db
		_file_player.play()
	else:
		_voices.append({
			"phase": 0.0,
			"freq": NoteData.frequency_hz(midi),
			"elapsed": 0.0,
			"remaining": duration,
			"amplitude": db_to_linear(vol_db),
			"profile": _profile,
		})
	note_played.emit(midi, NoteData.from_midi(midi))
	dbg_notes_played += 1
	return true


## Percusion corta para marcar los golpes del reto ritmico (tap del jugador
## y previsualizacion del patron).
func play_tap_sound(volume_db: float = -6.0) -> void:
	_tap_player.stream = _tap_stream
	_tap_player.volume_db = volume_db
	_tap_player.play()
	dbg_taps_played += 1


## Pista auditiva: reproduce una secuencia de notas separadas por beat_sec.
func play_progression(names: Array[String], beat_sec: float = 0.45) -> void:
	_prog_gen += 1
	var gen := _prog_gen
	for i in names.size():
		if i == 0:
			play_note_name(names[i])
		else:
			var note := names[i]
			# Nota programada con "generacion": stop_all() sube la generacion y
			# la nota fantasma se descarta antes de sonar (ESC a mitad de la
			# previsualizacion). Godot 4.7 no tiene invalidate() en SceneTreeTimer.
			var timer := get_tree().create_timer(i * beat_sec)
			_scheduled.append(timer)
			timer.timeout.connect(_play_progression_note.bind(note, gen))


func _play_progression_note(note: String, gen: int) -> void:
	if gen != _prog_gen:
		return  # la secuencia fue cortada (stop_all) antes de este pulso
	play_note_name(note)


## Corta todas las notas y rearma el sintetizador.
func stop_all() -> void:
	# Subir la generacion hace que cualquier nota programada pendiente se
	# descarte al llegar su timer (los SceneTreeTimer se auto-liberan al disparar).
	_prog_gen += 1
	_scheduled.clear()
	_voices.clear()
	_player.stop()
	_file_player.stop()
	_player.play()
	_playback = _player.get_stream_playback()
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	if _playback == null:
		return
	# Rellenar exactamente los frames transcurridos desde la llamada anterior
	# (limite: espacio disponible en el buffer del generador).
	var now := Time.get_ticks_usec()
	var wanted := int(round(float(now - _last_usec) / 1_000_000.0 * float(SAMPLE_RATE)))
	_last_usec = now
	var avail := _playback.get_frames_available()
	if wanted > avail:
		dbg_dropped += wanted - avail  # frames perdidos = micro-cortes audibles
	wanted = clampi(wanted, 0, avail)
	dbg_generated += wanted
	var frame_time := 1.0 / float(SAMPLE_RATE)
	for _frame in wanted:
		var out := 0.0
		var active := 0
		var i := _voices.size() - 1
		while i >= 0:
			var voice: Dictionary = _voices[i]
			var profile: Dictionary = voice.get("profile", _profile)
			var attack: float = profile["attack"]
			voice["elapsed"] = float(voice["elapsed"]) + frame_time
			voice["remaining"] = float(voice["remaining"]) - frame_time
			var phase := fmod(float(voice["phase"]) + float(voice["freq"]) * frame_time, 1.0)
			voice["phase"] = phase
			var t := float(voice["elapsed"])
			var env := 0.0
			if t < attack:
				env = t / attack
			else:
				env = exp(-(t - attack) * float(profile["decay"]))
			# Ramp final: evita el "golpe" (corte brusco) cuando la nota
			# termina con ambiente alto (la campana apaga lento).
			var rem := float(voice["remaining"])
			if rem < 0.12:
				env *= maxf(0.0, rem / 0.12)
			var body := _wave_at(phase)
			if waveform == Waveform.SINE:
				# Armonicos del timbre activo: cada ratio se apaga a su propia
				# velocidad (en "lira" el 2o y 3er armonico se apagan rapido y dan
				# el ataque "punteado" de la cuerda pulsada; "campana" usa ratios
				# inarmonicos 2.02/3.06/4.21 que baten entre si; "flauta" casi
				# ninguno, con ataque suave y apagado corto).
				var tail := maxf(t - attack, 0.0)
				for h in profile["harmonics"]:
					var hp := fmod(phase * float(h["ratio"]), 1.0)
					body += _sine_at(hp) \
						* float(h["amp"]) * exp(-tail * float(h["decay"]))
			# Normalizamos la voz: fundamental + armonicos nunca suman mas de
			# 1.0 de amplitud (asi una sola nota no llega ya al techo).
			out += body * env * float(voice["amplitude"]) * _profile_norm(profile)
			active += 1
			if float(voice["remaining"]) <= 0.0 or env < 0.002:
				_voices.remove_at(i)
			i -= 1
		# Headroom por polifonia: con varias notas la mezcla no satura.
		if active > 1:
			out /= float(active)
		# Limitador suave SOLO en la rodilla: por debajo de 0.85 la senal es 100% lineal.
		var mag := absf(out)
		if mag > 0.85:
			var soft := 0.85 + 0.15 * tanh((mag - 0.85) / 0.15)
			out = soft if out > 0.0 else -soft
		_playback.push_frame(Vector2(out, out))


## Muestra de la onda en la fase [0, 1). Tabla precalculada para seno;
## triangular analitica (mas armonicos, suena a "flauta dulce").
func _wave_at(phase: float) -> float:
	if waveform == Waveform.TRIANGLE:
		if phase < 0.25:
			return 4.0 * phase
		elif phase < 0.75:
			return 2.0 - 4.0 * phase
		return 4.0 * phase - 4.0
	return _sine_at(phase)


## Seno con INTERPOLACION lineal en la tabla. La busqueda por truncamiento
## (int de un indice) cuantiza la amplitud y produce un "zumbido" aspero
## que el oye como distorsion, sobre todo en las notas agudas.
func _sine_at(phase: float) -> float:
	var idx := phase * float(TABLE_SIZE)
	var i := int(idx)
	var frac := idx - float(i)
	var a := _sine_table[i % TABLE_SIZE]
	var b := _sine_table[(i + 1) % TABLE_SIZE]
	return a + (b - a) * frac


static var _norm_cache: Dictionary = {}


## Headroom de amplitud del timbre: 1 / (1 + suma de armonicos). Cacheado.
func _profile_norm(profile: Dictionary) -> float:
	if _norm_cache.has(profile):
		return float(_norm_cache[profile])
	var gain := 1.0
	for h in profile["harmonics"]:
		gain += float(h["amp"])
	var n := 1.0 / gain
	_norm_cache[profile] = n
	return n


## Busca assets/audio/notes/<timbre>/Do4.wav (horneado offline, sin aliasing
## ni click final, pico 0.5). Cachea por (timbre, midi); si no hay archivo
## (nota fuera del rango horneado) devuelve null y se usa el sintetizador.
func _get_file_stream(midi: int) -> AudioStream:
	if not prefer_sample_files:
		return null
	var key := "%s|%d" % [_timbre, midi]
	if _file_streams.has(key):
		return _file_streams[key]
	var note_name := NoteData.from_midi(midi)
	var found: AudioStream = null
	for candidate in [note_name, note_name.to_lower()]:
		var path: String = FILE_DIR + _timbre + "/" + String(candidate) + ".wav"
		if ResourceLoader.exists(path):
			found = load(path)
			break
	_file_streams[key] = found
	if found == null:
		print_rich("[color=gray][NoteAudioPlayer] Sin WAV para %s/%s: usando sintetizador.[/color]" % [_timbre, note_name])
	return found


## Percusion corta para marcar los golpes del reto ritmico (tap del jugador
## y previsualizacion del patron). Ruido paso-bajo (el ruido blanco crudo suena
## "crujiente") + cuerpo de seno 170 Hz, con fade final para no micro-cliqear.
func _build_tap() -> AudioStreamWAV:
	const SR := 44100
	var frame_count := int(0.07 * SR)
	var fade := int(0.004 * SR)
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	var noise := 0.0
	for i in frame_count:
		var t := float(i) / SR
		var env := exp(-t * 55.0)
		if i >= frame_count - fade:
			env *= float(frame_count - i) / float(fade)
		noise = noise * 0.55 + (randf() * 2.0 - 1.0) * 0.45
		var sample := noise * 0.5 * env + sin(TAU * 170.0 * t) * 0.45 * env
		var value := int(clampf(sample, -1.0, 1.0) * 30000.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = data
	return wav
