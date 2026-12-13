class_name SoundMagicController
extends Node
## Corazon del sistema de hechizos musicales: recibe un SpellChallengeData,
## reproduce una previsualizacion, corre el reloj/metronomo segun corresponda
## y evalua las entradas del jugador (notas para ESCALA/INTERVALO, taps para
## RITMO). Emite las senales que consumen la UI.

signal challenge_started(data: SpellChallengeData)
signal input_evaluated(result_text: String, is_accurate: bool)
signal progress_updated(current: int, total: int)
signal challenge_solved(data: SpellChallengeData)
signal challenge_failed(reason: String)
## Juicio de un golpe sobre la partitura: "perfect" | "ok" | "miss".
signal tap_judged(slot_index: int, result: String, offset_ms: float)
## La demo del patron esta sonando en ese hueco (para que la partitura brille).
signal pattern_demo(slot_index: int)

enum Phase { IDLE, PREVIEW, COUNT_IN, INPUT, DONE }

@export var clock: MetronomeClock
@export var note_player: NoteAudioPlayer
@export var repeat_bars: int = 2   # cuantas veces se toca el patron ritmico

var current_data: SpellChallengeData = null
var phase: Phase = Phase.IDLE

var _sequence: Array[String] = []   # notas esperadas (ESCALA/INTERVALO)
var _note_index := 0
var _errors := 0
var _expected_times: PackedFloat64Array = PackedFloat64Array()  # RITMO: segundos objetivo
var _judged: Dictionary = {}        # RITMO: indice esperado -> "perfect"|"ok"
var _score_sum := 0.0

## Resultado del ultimo cierre de reto, legible por la UI: {success, reason,
## rhythm, total, perfect, ok, misses, accuracy_pct, required_pct,
## notes_ok, errors}.
var last_result: Dictionary = {}
var _max_abs_ms := 0.0   # mayor desvio (ms) entre todos los golpes puntuados
var _preview_token := 0             # invalida previsualizaciones pendientes
var _preview_seq := 0               # serie de preview: al reintentar, la anterior muere


func _ready() -> void:
	_ensure_clock_connected()


## Engancha las senales del reloj si aun no lo estaban.
## Ojo: quien pone 'clock' (GameMain o la arena) puede hacerlo DESPUES de
## nuestro _ready, por eso esto se vuelve a llamar en start_challenge.
func _ensure_clock_connected() -> void:
	if clock == null:
		return
	if not clock.beat_tick.is_connected(_on_beat_tick):
		clock.beat_tick.connect(_on_beat_tick)
	if not clock.count_in_done.is_connected(_on_count_in_done):
		clock.count_in_done.connect(_on_count_in_done)


## Inicia un reto: valida, previsualiza y pasa a la fase de entrada.
func start_challenge(data: SpellChallengeData) -> void:
	stop_challenge()
	_ensure_clock_connected()
	var problems := data.validate()
	if not problems.is_empty():
		challenge_failed.emit("Reto mal configurado: " + ", ".join(problems))
		return
	current_data = data
	phase = Phase.PREVIEW
	challenge_started.emit(data)
	# Algunos retos exigen su propio timbre (arpegio de arpa): GameMain
	# restituye el timbre de la zona al cerrar el reto.
	if data.timbre != "":
		note_player.set_timbre(data.timbre)

	if data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		clock.configure(data.bpm, data.beats_per_bar, data.count_in_beats)
		_build_expected_times()
		_progress(0)
		await _preview_rhythm(data)
		if _preview_token != current_data.get_instance_id():
			return
		if phase != Phase.PREVIEW:
			return
		phase = Phase.COUNT_IN if data.count_in_beats > 0 else Phase.INPUT
		clock.start()
	else:
		_sequence.clear()
		_sequence.append_array(data.required_note_sequence())
		_note_index = 0
		_errors = 0
		_progress(0)
		input_evaluated.emit("Escucha la secuencia...", true)
		var beat := 60.0 / data.bpm
		note_player.play_progression(_sequence, beat)
		await get_tree().create_timer(_sequence.size() * beat + 0.35).timeout
		if phase != Phase.PREVIEW:
			return
		phase = Phase.INPUT
		if data.accessibility_step_mode:
			input_evaluated.emit("Modo paso a paso: tócala a tu ritmo", true)
		else:
			input_evaluated.emit("¡Ahora tócala tú!", true)


## Entrada de nota (desde el teclado virtual/físico) para ESCALA/INTERVALO.
func register_note(note_name: String) -> void:
	if current_data == null or phase != Phase.INPUT:
		return
	if current_data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		return  # en ritmico la tecla solo hace sonido, no cuenta
	if _sequence.is_empty():
		return
	var expected := _sequence[_note_index]
	# Comparacion por semitono: la tecla del bemol se rotula segun el reto
	# (Sib4 en Fa mayor) pero la tecla fisica del teclado emite La#4; lo que
	# debe coincidir es la nota, no su grafia.
	if NoteData.to_midi(note_name) == NoteData.to_midi(expected):
		_note_index += 1
		_progress(_note_index)
		if _note_index >= _sequence.size():
			input_evaluated.emit("¡Secuencia completa!", true)
			_finish(true)
		else:
			var next := _sequence[_note_index]
			input_evaluated.emit("¡Correcto! Sigue con %s" % next, true)
	else:
		_errors += 1
		if current_data.accessibility_step_mode:
			input_evaluated.emit("Escucha de nuevo: busca %s" % expected, false)
		elif _errors >= current_data.max_errors:
			_finish(false, "Demasiadas notas incorrectas (%d)." % _errors)
		else:
			input_evaluated.emit(
				"Nota incorrecta (%d/%d): escucha %s" % [_errors, current_data.max_errors, expected],
				false,
			)


## Entrada de golpe (Space / boton "TAP") para RITMO.
func register_tap() -> void:
	if current_data == null or phase != Phase.INPUT:
		return
	if current_data.challenge_type != SpellChallengeData.ChallengeType.RHYTHM:
		return
	# Sonido inmediato del tap: solo percusion (los retos de ritmo no usan
	# notas: la nota de la zona sonaba como un armonico extra bajo cada golpe).
	note_player.play_tap_sound()

	var now := clock.run_time_sec()
	var tol := current_data.tolerance_ms / 1000.0
	var acc := current_data.acceptable_ms / 1000.0
	if current_data.accessibility_step_mode:
		acc = maxf(acc, clock.beat_seconds() * 0.75)  # ventana muy generosa

	var best_index := -1
	var best_dt := INF
	for i in _expected_times.size():
		if _judged.has(i):
			continue
		var dt := now - _expected_times[i]
		if absf(dt) < absf(best_dt):
			best_dt = dt
			best_index = i

	if best_index < 0:
		return
	if abs(best_dt) <= tol:
		_judged[best_index] = "perfect"
		_score_sum += 1.0
		_max_abs_ms = maxf(_max_abs_ms, absf(best_dt) * 1000.0)
		tap_judged.emit(best_index, "perfect", best_dt * 1000.0)
		input_evaluated.emit("¡A tiempo!", true)
	elif abs(best_dt) <= acc:
		_judged[best_index] = "ok"
		_score_sum += 0.6
		_max_abs_ms = maxf(_max_abs_ms, absf(best_dt) * 1000.0)
		tap_judged.emit(best_index, "ok", best_dt * 1000.0)
		input_evaluated.emit("Adelantado" if best_dt < 0.0 else "Atrasado", true)
	else:
		input_evaluated.emit("Golpe libre (no cuenta)", false)
		return
	_progress(_judged.size())


func stop_challenge() -> void:
	if clock != null:
		clock.stop()
	if note_player != null:
		note_player.stop_all()
	phase = Phase.IDLE
	if current_data != null:
		_preview_token = current_data.get_instance_id()
	_current_data_reset()


func _current_data_reset() -> void:
	_sequence.clear()
	_judged.clear()
	_expected_times.clear()
	_score_sum = 0.0
	_note_index = 0
	_errors = 0
	_max_abs_ms = 0.0
	last_result = {}


# ------------------------------------------------------------------ ritmico

## Rango por precision ritmica: la figura clave es el DESVIO MAXIMO entre
## golpes puntuados (un 100% de aciertos puede esconder golpes a ±120 ms).
static func rhythm_rank(max_ms: float) -> String:
	if max_ms <= 20.0:
		return "Tempo Perfecto ✦"
	if max_ms <= 40.0:
		return "Excelente"
	if max_ms <= 70.0:
		return "Notable"
	return "Aprobado"

func _build_expected_times() -> void:
	_expected_times.clear()
	var beat := clock.beat_seconds()
	for bar in repeat_bars:
		for b in current_data.rhythm_beats:
			_expected_times.append((float(bar) * float(current_data.beats_per_bar) + float(b)) * beat)


func _preview_rhythm(data: SpellChallengeData) -> void:
	_preview_token = data.get_instance_id()
	_preview_seq += 1
	var seq := _preview_seq
	# Ronda 40: metrónomo al 60 % durante la escucha del ejemplo. Fire-and-forget:
	# corre en paralelo al patrón y se apaga solo si la fase o la serie cambian.
	_preview_metronome(data, seq)
	var beat := 60.0 / data.bpm
	input_evaluated.emit("Observa y ESCUCHA el patrón de la partitura...", true)
	await get_tree().create_timer(beat).timeout
	# Una pasada del patron (barra 0) con tap + nota raiz, en tiempos exactos.
	var prev_beat := 0.0
	var slot := 0
	for b in data.rhythm_beats:
		var wait := (float(b) - prev_beat) * beat
		prev_beat = float(b)
		if wait > 0.0:
			await get_tree().create_timer(wait).timeout
		if phase != Phase.PREVIEW or _preview_seq != seq:
			return
		pattern_demo.emit(slot)
		note_player.play_tap_sound()
		slot += 1
	# Cierre SIN colchon: el timer termina exactamente al acabar el compas
	# del patron, para que el conteo (clock.start) arranque "a tiempo" y el
	# primer click caiga sobre la rejilla de pulsos del ejemplo.
	await get_tree().create_timer(float(data.beats_per_bar - data.rhythm_beats.max()) * beat).timeout


## Metrónomo de la escucha del ejemplo (ronda 40): un click por negra de la
## barra, con acento en la primera, al 60 % de volumen (pedido del usuario).
## Corre en paralelo al patrón con los mismos timers (mismo frame de referencia,
## sin deriva audible); muere solo si el reto se reinicia o se salta.
func _preview_metronome(data: SpellChallengeData, seq: int) -> void:
	var beat := 60.0 / data.bpm
	await get_tree().create_timer(beat).timeout
	for i in data.beats_per_bar:
		if phase != Phase.PREVIEW or _preview_seq != seq:
			return
		clock.play_demo_click(i == 0)
		await get_tree().create_timer(beat).timeout


func _on_beat_tick(beat_number: int, is_count_in: bool) -> void:
	if current_data == null:
		return
	if current_data.challenge_type != SpellChallengeData.ChallengeType.RHYTHM:
		return
	# Ultimo pulso del conteo: desde aqui el jugador YA puede golpear Space
	# (intento rítmico), de modo que un golpe anticipado se juzga contra el
	# primer pulso objetivo ("Adelantado" si cae en la ventana).
	if is_count_in and phase == Phase.COUNT_IN \
			and beat_number == current_data.count_in_beats - 1:
		phase = Phase.INPUT
		input_evaluated.emit("Último pulso del conteo: puedes entrar ya", true)
	if phase == Phase.INPUT:
		if beat_number >= repeat_bars * current_data.beats_per_bar:
			_finish_rhythm()


func _on_count_in_done() -> void:
	if current_data != null \
			and current_data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		phase = Phase.INPUT
		input_evaluated.emit("¡Toca ESPACIO en cada marca de la partitura!", true)


## Regla R20: para pasar un ejercicio ritmico hay que TOCAR TODOS los sonidos
## de la partitura y que NINGUN golpe pase de ±100 ms de precision. Si no se
## cumple, el reto queda abierto y el panel ofrece «Reintentar» (demo + conteo
## desde cero) o «Salir del reto».
const RHYTHM_MAX_MS := 100.0


func _finish_rhythm() -> void:
	var total := _expected_times.size()
	if total == 0:
		_finish(false, "El patron ritmico esta vacio.")
		return
	var accuracy := _score_sum / float(total)
	var pct := int(roundf(accuracy * 100.0))
	# Los huecos sin golpe se pintan como "miss" en la partitura.
	for i in total:
		if not _judged.has(i):
			tap_judged.emit(i, "miss", 0.0)
	var judged_all: bool = _judged.size() == total
	var within: bool = _max_abs_ms <= RHYTHM_MAX_MS
	if judged_all and within:
		_finish(true)
	else:
		var reason := ""
		if not judged_all:
			reason = "Te faltaron %d golpes de %d: hay que tocar todos los sonidos." % [
				total - _judged.size(), total,
			]
		else:
			reason = "Precision de ±%d ms: se exige ±100 ms golpe a golpe." % [
				int(roundf(_max_abs_ms)),
			]
		_finish(false, reason)


## Posiciones (en pulsos, cubriendo las repeticiones) de cada hueco del patron.
## La UI la usa para dibujar la partitura ritmica.
func expected_beat_positions() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if current_data == null:
		return out
	for bar in repeat_bars:
		for b in current_data.rhythm_beats:
			out.append(float(bar) * float(current_data.beats_per_bar) + float(b))
	return out


## Duraciones sonoras (pulsos) de cada hueco, paralelas a
## expected_beat_positions. Vacías en retos clásicos sin rhythm_durs.
func expected_beat_durations() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if current_data == null:
		return out
	for bar in repeat_bars:
		for d in current_data.rhythm_durs:
			out.append(float(d))
	return out


func _finish(success: bool, reason: String = "") -> void:
	phase = Phase.DONE
	clock.stop()
	# Publicar el resultado para el panel que muestra la UI (el reto ya no
	# se cierra solo: el jugador ve su precision antes de volver).
	var rhythm := current_data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM
	var perfect := 0
	var ok := 0
	if rhythm:
		for verdict in _judged.values():
			if verdict == "perfect":
				perfect += 1
			elif verdict == "ok":
				ok += 1
	var total := _expected_times.size() if rhythm else _sequence.size()
	var pct := 0
	if rhythm:
		pct = int(roundf(_score_sum / float(maxi(1, total)) * 100.0))
	elif success:
		pct = 100
	last_result = {
		"success": success,
		"reason": reason,
		"rhythm": rhythm,
		"total": total,
		"perfect": perfect,
		"ok": ok,
		"misses": maxi(0, total - perfect - ok),
		"accuracy_pct": pct,
		"required_pct": int(roundf(current_data.required_accuracy * 100.0)),
		"notes_ok": _note_index,
		"errors": _errors,
		"max_abs_ms": _max_abs_ms,
		"rank": rhythm_rank(_max_abs_ms) if rhythm else "",
	}
	if success:
		challenge_solved.emit(current_data)
	else:
		challenge_failed.emit(reason)


func _progress(value: int) -> void:
	var total := 0
	if current_data != null:
		match current_data.challenge_type:
			SpellChallengeData.ChallengeType.RHYTHM:
				total = _expected_times.size()
			_:
				total = _sequence.size()
	progress_updated.emit(value, total)
