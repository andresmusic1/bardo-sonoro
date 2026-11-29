class_name NoteAudioPlayer
extends Node
## Reproduce cualquier nota (Do4..Do5 por defecto, ampliable por el teclado).
## Por defecto sintetiza una cuerda pulsada tipo "lira de bardo" (fundamental
## + armonicos 2o/3o que se apagan antes) con AudioStreamGenerator: suena
## identica en todas las octavas, sin depender de assets externos.
## Si prefer_sample_files = true, usa primero res://assets/audio/notes/<Nota>.

signal note_played(midi: int, note_name: String)

enum Waveform { SINE, TRIANGLE }

const SAMPLE_RATE := 44100
const FILE_DIR := "res://assets/audio/notes/"
const FILE_EXTS: Array[String] = [".wav", ".ogg", ".mp3"]
const TABLE_SIZE := 2048

@export var waveform: Waveform = Waveform.SINE
@export var default_volume_db: float = -8.0
@export var note_duration: float = 0.9
@export var prefer_sample_files: bool = false  # prioriza MP3/OGG de assets/audio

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
		})
	note_played.emit(midi, NoteData.from_midi(midi))
	return true


## Percusion corta para marcar los golpes del reto ritmico (tap del jugador
## y previsualizacion del patron).
func play_tap_sound(volume_db: float = -6.0) -> void:
	_tap_player.stream = _tap_stream
	_tap_player.volume_db = volume_db
	_tap_player.play()


## Pista auditiva: reproduce una secuencia de notas separadas por beat_sec.
func play_progression(names: Array[String], beat_sec: float = 0.45) -> void:
	for i in names.size():
		if i == 0:
			play_note_name(names[i])
		else:
			var note := names[i]
			get_tree().create_timer(i * beat_sec).timeout.connect(play_note_name.bind(note))


## Corta todas las notas y rearma el sintetizador.
func stop_all() -> void:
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
	wanted = clampi(wanted, 0, _playback.get_frames_available())
	var frame_time := 1.0 / float(SAMPLE_RATE)
	var attack := 0.006
	for _frame in wanted:
		var out := 0.0
		var i := _voices.size() - 1
		while i >= 0:
			var voice: Dictionary = _voices[i]
			voice["elapsed"] = float(voice["elapsed"]) + frame_time
			voice["remaining"] = float(voice["remaining"]) - frame_time
			var phase := fmod(float(voice["phase"]) + float(voice["freq"]) * frame_time, 1.0)
			voice["phase"] = phase
			var t := float(voice["elapsed"])
			var env := 0.0
			if t < attack:
				env = t / attack
			else:
				env = exp(-(t - attack) * 1.8)
			var body := _wave_at(phase)
			if waveform == Waveform.SINE:
				# Cuerda pulsada lirica: 2o y 3er armonico se apagan mas rápido,
				# dando ataque "punteado" en vez de seno puro.
				var tail := maxf(t - attack, 0.0)
				var p2 := fmod(phase * 2.0, 1.0)
				var p3 := fmod(phase * 3.0, 1.0)
				body += _sine_table[int(p2 * float(TABLE_SIZE)) % TABLE_SIZE] * 0.34 * exp(-tail * 3.4)
				body += _sine_table[int(p3 * float(TABLE_SIZE)) % TABLE_SIZE] * 0.14 * exp(-tail * 5.5)
			out += body * env * float(voice["amplitude"])
			if float(voice["remaining"]) <= 0.0 or env < 0.002:
				_voices.remove_at(i)
			i -= 1
		out = clampf(out, -1.0, 1.0)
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
	return _sine_table[int(phase * float(TABLE_SIZE)) % TABLE_SIZE]


## Busca assets/audio/notes/Do4.wav, do4.wav, Do4.ogg... Cachea el resultado.
## Solo se usa si prefer_sample_files; si no, siempre pasa por el sintetizador.
func _get_file_stream(midi: int) -> AudioStream:
	if not prefer_sample_files:
		return null
	if _file_streams.has(midi):
		return _file_streams[midi]
	var note_name := NoteData.from_midi(midi)
	var found: AudioStream = null
	for candidate in [note_name, note_name.to_lower()]:
		for ext in FILE_EXTS:
			var path: String = FILE_DIR + String(candidate) + ext
			if ResourceLoader.exists(path):
				found = load(path)
				break
		if found != null:
			break
	_file_streams[midi] = found
	if found == null:
		print_rich("[color=gray][NoteAudioPlayer] Sin archivo para %s: usando sintetizador (AudioStreamGenerator).[/color]" % note_name)
	return found


## Ruido blanco con envolvente exponencial + tono grave: "tap" de percusion.
func _build_tap() -> AudioStreamWAV:
	const SR := 44100
	var frame_count := int(0.07 * SR)
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	for i in frame_count:
		var t := float(i) / SR
		var env := exp(-t * 55.0)
		var sample := (randf() * 2.0 - 1.0) * 0.55 * env + sin(TAU * 170.0 * t) * 0.45 * env
		var value := int(clampf(sample, -1.0, 1.0) * 32000.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = data
	return wav
