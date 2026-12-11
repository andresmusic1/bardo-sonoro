class_name MetronomeClock
extends Node
## Reloj de pulso preciso basado en BPM. Usa Time.get_ticks_usec() como reloj
## maestro (posiciones absolutas por pulso) para no acumular deriva cuando el
## frame rate fluctua. Hace "click" audible y avisa cada pulso por senal.

signal beat_tick(beat_number: int, is_count_in: bool)
signal clock_started
signal clock_stopped
signal count_in_done

enum State { STOPPED, COUNT_IN, RUNNING }

@export var bpm: float = 90.0
@export var beats_per_bar: int = 4
@export var count_in_beats: int = 4       # 0 desactiva el pre-conteo
@export var click_volume_db: float = -10.0

var state: State = State.STOPPED

var _run_start_usec := 0   # instante del pulso 0 de la ejecucion
var _next_beat := 0        # negativo durante el pre-conteo
var _click_player: AudioStreamPlayer
var _click_strong: AudioStreamWAV
var _click_soft: AudioStreamWAV


func _ready() -> void:
	_click_player = AudioStreamPlayer.new()
	_click_player.max_polyphony = 8
	add_child(_click_player)
	_click_strong = _build_click(1567.98, 0.05)  # Sol6: acento de inicio de compas
	_click_soft = _build_click(1046.50, 0.04)    # Do6: pulso debil


## Duracion de un pulso en segundos (beat_duration = 60 / bpm).
func beat_seconds() -> float:
	return 60.0 / maxf(bpm, 1.0)


## Configura el reloj desde un SpellChallengeData (exige reloj detenido).
func configure(new_bpm: float, new_beats_per_bar: int, new_count_in: int) -> void:
	assert(state == State.STOPPED, "Deten el reloj antes de reconfigurarlo.")
	bpm = new_bpm
	beats_per_bar = new_beats_per_bar
	count_in_beats = new_count_in


func start() -> void:
	if state != State.STOPPED:
		stop()
	# El beat 0 debe ocurrir DESPUES del pre-contteo: desplazamos el inicio
	# para que los conteos caigan en tiempos negativos (-c*beat .. -1*beat)
	# y el pulso 0 de la ejecucion suene un pulso despues del "1".
	var beat_us := beat_seconds() * 1_000_000.0
	_run_start_usec = Time.get_ticks_usec() + int(round(float(count_in_beats) * beat_us))
	_next_beat = -count_in_beats
	state = State.COUNT_IN if count_in_beats > 0 else State.RUNNING
	clock_started.emit()


func stop() -> void:
	if state != State.STOPPED:
		state = State.STOPPED
		clock_stopped.emit()


## Segundos desde el pulso 0. Negativo durante el pre-conteo (util para UI).
func run_time_sec() -> float:
	if _run_start_usec == 0:
		return 0.0
	return float(Time.get_ticks_usec() - _run_start_usec) / 1_000_000.0


## Tiempo (s desde el pulso 0) en que debe ocurrir un beat del patron.
func beat_to_time(beat: float) -> float:
	return beat * beat_seconds()


## Convierte un instante (s) en posicion de beat (para depuracion/UI).
func time_to_beat(time_sec: float) -> float:
	return time_sec / beat_seconds()


func is_running() -> bool:
	return state != State.STOPPED


func _process(_delta: float) -> void:
	if state == State.STOPPED:
		return
	var beat_us := beat_seconds() * 1_000_000.0
	var now := Time.get_ticks_usec()
	while state != State.STOPPED:
		var due_usec := _run_start_usec + int(round(_next_beat * beat_us))
		if now < due_usec:
			break
		# Seguridad ante un cuelgue largo: resincroniza sin emitir una rafaga de ticks.
		if now - due_usec > 4.0 * beat_us:
			_next_beat = int((now - _run_start_usec) / beat_us)
			continue
		if _next_beat >= 0:
			if state == State.COUNT_IN:
				state = State.RUNNING
				count_in_done.emit()
			_play_click(_next_beat % beats_per_bar == 0)
			beat_tick.emit(_next_beat, false)
		else:
			var count_index := _next_beat + count_in_beats
			_play_click(count_index % beats_per_bar == 0)
			beat_tick.emit(count_index, true)
		_next_beat += 1


func _play_click(accent: bool) -> void:
	_click_player.stream = _click_strong if accent else _click_soft
	_click_player.volume_db = click_volume_db
	_click_player.play()


## Click del metrónomo para la escucha del ejemplo del patrón (ronda 40).
## El usuario lo pidió al 60 % de volumen (lineal ≈ -4.4 dB): presente pero sin
## tapar la partitura. Reusa el par de clicks del reloj (acento Sol6 / débil Do6).
func play_demo_click(accent: bool) -> void:
	_click_player.stream = _click_strong if accent else _click_soft
	_click_player.volume_db = linear_to_db(0.6)
	_click_player.play()


## Genera un click corto (senoide con envolvente exponencial) como WAV en memoria.
func _build_click(freq_hz: float, duration_sec: float) -> AudioStreamWAV:
	const SR := 44100
	var frame_count := int(duration_sec * SR)
	var data := PackedByteArray()
	data.resize(frame_count * 2)
	for i in frame_count:
		var t := float(i) / SR
		var env := exp(-t * 45.0)
		if i < 55:  # ataque 1.2 ms: convierte el "pop" inicial en "tick"
			env *= float(i) / 55.0
		elif i >= frame_count - 180:  # fade final: el click no se corta a 0.10 (micro-click)
			env *= float(frame_count - i) / 180.0
		# senoides puras (fundamental + 2do armonico): sin aliasing
		var sample := (sin(TAU * freq_hz * t) + 0.3 * sin(TAU * freq_hz * 2.0 * t)) * 0.85 * env
		var value := int(clampf(sample, -1.0, 1.0) * 32000.0)
		data[i * 2] = value & 0xFF
		data[i * 2 + 1] = (value >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = data
	return wav
