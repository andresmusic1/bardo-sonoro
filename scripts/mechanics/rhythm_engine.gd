class_name RhythmEngine
extends RefCounted
## Motor ÚNICO de generación rítmica procedural (ampliación ronda 45).
## Sirva a los 4 niveles × 6 bosques × 2 minijuegos (48 configs .tres) sin
## duplicar código: toda la pedagogía vive en RhythmForestConfig.
##
## Modelo interno: rejilla de 16 unidades de semicorchea por compás 4/4.
##   negra=4 · blanca=8 · corchea=2 · semicorchea=1
##   corchea_pareja=4 (dos golpes) · semicorchea_pareja=2 (dos golpes)
##   silencios: sil_negra=4 · sil_corchea=2 · sil_semicorchea=1
## Cada patrón suma EXACTAMENTE 16 unidades (4 tiempos). La salida son los
## golpes (ataques) en pulsos, compatibles con SpellChallengeData.rhythm_beats.
##
## Reglas duras: nunca 4 semicorcheas consecutivas (tope configurable, 3 por
## defecto); densidad dentro del rango; negra/blanca sólo sobre pulsos fuertes.
## RNG con semilla opcional (pruebas reproducibles) e historial anti-repetición.

const BAR_UNITS := 16   # semicorcheas por compás 4/4

## Duración en unidades de cada evento (figura sonora o silencio).
const EVENT_DURATIONS := {
	"negra": 4, "blanca": 8,
	"corchea": 2, "corchea_pareja": 4,
	"semicorchea": 1, "semicorchea_pareja": 2,
	"sil_negra": 4, "sil_corchea": 2, "sil_semicorchea": 1,
}

## Golpes que produce cada evento al sonar (0 en silencios).
const EVENT_ATTACKS := {
	"negra": 1, "blanca": 1,
	"corchea": 1, "corchea_pareja": 2,
	"semicorchea": 1, "semicorchea_pareja": 2,
	"sil_negra": 0, "sil_corchea": 0, "sil_semicorchea": 0,
}

## Desplazamiento interno (unidades) de cada golpe dentro de su evento.
const EVENT_OFFSETS := {
	"negra": [0], "blanca": [0],
	"corchea": [0], "corchea_pareja": [0, 2],
	"semicorchea": [0], "semicorchea_pareja": [0, 1],
	"sil_negra": [], "sil_corchea": [], "sil_semicorchea": [],
}

var _config: RhythmForestConfig
var _history: Array[String] = []   # claves recientes (anti-repetición)
## Historia corta a propósito: si cubriera TODOS los patrones válidos de una
## config, el rechazo la agotaría y el fallback repetiría el último patrón.
const HISTORY_LIMIT := 6
const MAX_ATTEMPTS := 200


func _init(config: RhythmForestConfig) -> void:
	_config = config


## Genera un ejercicio. beats = golpes en pulsos (0..4); durs = duración
## sonora de cada golpe en pulsos (paralela a beats: negra=1.0, corchea=0.5,
## semicorchea=0.25); bpm dentro del rango.
## Devuelve Dictionary {beats, durs, bpm, units, attempts}. Con seed >= 0 el
## resultado es reproducible. El patrón devuelto SIEMPRE cumple las reglas
## (el fallback es el primer patrón válido visto; puede repetir el historial
## cuando hay pocos patrones posibles).
func generate(seed: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed >= 0:
		rng.seed = seed
	else:
		rng.seed = randi()
	var bpm: int = rng.randi_range(_config.bpm_min, _config.bpm_max)
	var attempts := 0
	var best: Dictionary = {}
	var best_alt: Dictionary = {}
	var last_walk: Dictionary = {}
	while attempts < MAX_ATTEMPTS:
		attempts += 1
		var walk: Dictionary = _walk(rng)
		last_walk = walk
		var units: Array[int] = walk["units"]
		if not check_pattern(units, _config).is_empty():
			continue
		if best.is_empty():
			best = walk
		elif best_alt.is_empty() and _key(units) != _key(best["units"]):
			best_alt = walk
		var key := _key(units)
		if _history.has(key):
			continue   # anti-repetición: busca otro patrón válido nuevo
		_record(key)
		return _pack(walk, bpm, attempts)
	# Fallback: patrón válido distinto del último registrado si existe.
	var last_key := _history[_history.size() - 1] if not _history.is_empty() else ""
	var chosen: Dictionary = best
	if not best_alt.is_empty() and _key(best["units"]) == last_key:
		chosen = best_alt
	if chosen.is_empty():
		chosen = last_walk
	return _pack(chosen, bpm, 0)


## Empaqueta el resultado de un walk (units+durs en unidades) en pulsos.
func _pack(walk: Dictionary, bpm: int, attempts: int) -> Dictionary:
	var units: Array[int] = walk["units"]
	var durs: Array[int] = walk["durs"]
	return {"beats": _to_beats(units), "durs": _to_beats(durs),
		"bpm": bpm, "units": units, "attempts": attempts}


## Construye el SpellChallengeData listo para start_challenge().
func build_challenge(seed: int = -1) -> SpellChallengeData:
	var res := generate(seed)
	var data := SpellChallengeData.new()
	data.title = _config.title
	data.hint = _config.hint
	data.challenge_type = SpellChallengeData.ChallengeType.RHYTHM
	data.root_note = "Do4"
	data.bpm = float(res.bpm)
	data.beats_per_bar = 4
	data.rhythm_beats = res.beats
	data.rhythm_durs = res.durs
	data.count_in_beats = _config.count_in_beats
	data.tolerance_ms = _config.tolerance_ms
	data.acceptable_ms = _config.acceptable_ms
	data.required_accuracy = _config.required_accuracy
	return data


## Comprueba un patrón (golpes en unidades) contra las reglas de la config.
## Devuelve lista de problemas (vacía = válido). Estático: lo usan también
## las pruebas masivas.
static func check_pattern(units: Array[int], config: RhythmForestConfig) -> PackedStringArray:
	var problems := PackedStringArray()
	# 1. Rango y rejilla.
	for u in units:
		if u < 0 or u >= BAR_UNITS:
			problems.append("Golpe fuera del compás (unidad %d)." % u)
	# 2. Densidad de ataques.
	var n := units.size()
	if n < config.density_min or n > config.density_max:
		problems.append("Densidad %d fuera de [%d..%d]." % [n, config.density_min, config.density_max])
	# 3. Nunca semicorcheas consecutivas en exceso (regla dura: tope + 1).
	var sorted_units := units.duplicate()
	sorted_units.sort()
	var run := 1
	var worst := 1
	for i in range(1, sorted_units.size()):
		if sorted_units[i] == sorted_units[i - 1] + 1:
			run += 1
			worst = maxi(worst, run)
		else:
			run = 1
	if worst > config.max_semiquaver_run:
		problems.append("Grupo de %d semicorcheas consecutivas (tope %d)." % [worst, config.max_semiquaver_run])
	return problems


# ---------------------------------------------------------------- interno

## Camina la rejilla eligiendo eventos ponderados hasta llenar 16 unidades.
## Devuelve {units: golpes, durs: duración sonora de cada golpe en unidades
## de semicorchea}. Los golpes salen en orden ascendente (los eventos se
## eligen de izquierda a derecha y sus offsets son ascendentes), así que
## units y durs son paralelos.
func _walk(rng: RandomNumberGenerator) -> Dictionary:
	var pos := 0
	var units: Array[int] = []
	var durs: Array[int] = []
	while pos < BAR_UNITS:
		var left := BAR_UNITS - pos
		var keys: Array[String] = []
		var weights: Array[float] = []
		for ev in EVENT_DURATIONS:
			var dur: int = EVENT_DURATIONS[ev]
			var w: float = float(_config.weights.get(ev, 0.0))
			if w <= 0.0 or dur > left:
				continue
			# Negra y blanca sólo sobre pulsos fuertes.
			if (ev == "negra" or ev == "blanca") and pos % 4 != 0:
				continue
			# Bonus de síncopa: eventos con algún golpe fuera del pulso fuerte.
			if _config.syncopation > 0.0 and _is_offbeat(ev, pos):
				w *= 1.0 + 2.0 * _config.syncopation
			keys.append(ev)
			weights.append(w)
		if keys.is_empty():
			return {"units": [], "durs": []}   # no hay evento que quepa: intento inválido
		var chosen := _weighted_pick(rng, keys, weights)
		var offs: Array = EVENT_OFFSETS[chosen]
		if offs.is_empty():
			pos += EVENT_DURATIONS[chosen]
			continue   # silencio: consume la rejilla sin golpes ni duraciones
		var per: int = int(EVENT_DURATIONS[chosen] / float(offs.size()))
		for off in offs:
			units.append(pos + off)
			durs.append(per)
		pos += EVENT_DURATIONS[chosen]
	return {"units": units, "durs": durs}


func _is_offbeat(ev: String, pos: int) -> bool:
	for off in EVENT_OFFSETS[ev]:
		if (pos + off) % 4 != 0:
			return true
	return false


func _weighted_pick(rng: RandomNumberGenerator, keys: Array[String], weights: Array[float]) -> String:
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	var acc := 0.0
	for i in weights.size():
		acc += weights[i]
		if roll <= acc:
			return keys[i]
	return keys[keys.size() - 1]


func _to_beats(units: Array[int]) -> Array[float]:
	var beats: Array[float] = []
	for u in units:
		beats.append(float(u) / 4.0)   # 4 unidades por pulso
	return beats


func _key(units: Array[int]) -> String:
	var parts: Array[String] = []
	for u in units:
		parts.append(str(u))
	return ",".join(parts)


func _record(key: String) -> void:
	_history.append(key)
	if _history.size() > HISTORY_LIMIT:
		_history.pop_front()