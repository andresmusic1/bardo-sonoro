class_name SpellChallengeData
extends Resource
## Datos de un reto musical ("hechizo"). Se crea como recurso .tres en
## res://resources/challenges/ y se asigna al SpellTestArena (array `challenges`).

enum ChallengeType { SCALE, INTERVAL, RHYTHM }

@export_group("Presentacion")
@export var title: String = ""                # Nombre visible del hechizo
@export_multiline var hint: String = ""       # Pista pedagogica para el jugador
@export var boss: bool = false                # Reto de jefe: el portal se pinta oscuro

@export_group("Contenido musical")
@export var challenge_type: ChallengeType = ChallengeType.SCALE
@export var root_note: String = "Do4"         # Nota raiz (nomenclatura latina)
@export var target_notes: Array[String] = []  # Escala: secuencia completa; Intervalo: [nota objetivo]
@export var timbre: String = ""               # Timbre que exige el reto ("" = el de la zona)

@export_group("Ritmo (retos RHYTHM)")
@export_range(30.0, 240.0) var bpm: float = 90.0
@export_range(1, 12) var beats_per_bar: int = 4
@export var rhythm_beats: Array[float] = []   # Posiciones en pulsos dentro del compas
@export var rhythm_durs: Array[float] = []    # Duración sonora de cada golpe (pulsos), paralela a rhythm_beats
@export_range(0, 8) var count_in_beats: int = 4  # Pulsos de preparacion antes de grabar

@export_group("Evaluacion y accesibilidad")
@export_range(20.0, 500.0) var tolerance_ms: float = 130.0   # Ventana de "A tiempo"
@export_range(20.0, 900.0) var acceptable_ms: float = 220.0  # Ventana tolerada (Adelantado/Atrasado)
@export_range(0.0, 1.0) var required_accuracy: float = 0.70  # Fraccion de aciertos para resolver
@export var max_errors: int = 3               # Retos de notas: errores antes de fallar
@export var accessibility_step_mode: bool = false  # Respaldo sin presion de tiempo


static func type_label(t: ChallengeType) -> String:
	match t:
		ChallengeType.SCALE:
			return "Escala"
		ChallengeType.INTERVAL:
			return "Intervalo"
		_:
			return "Ritmo"


## Secuencia de notas que el jugador debe tocar. En INTERVALO incluye la raiz
## como primera nota para que el reto sea "raiz -> objetivo".
func required_note_sequence() -> Array[String]:
	var seq: Array[String] = []
	match challenge_type:
		ChallengeType.INTERVAL:
			seq.append(root_note)
			seq.append_array(target_notes)
		ChallengeType.SCALE:
			seq.append_array(target_notes)
		ChallengeType.RHYTHM:
			pass
	return seq


## Devuelve una lista de problemas de configuracion (vacia = reto valido).
func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	if title.is_empty():
		problems.append("Falta el titulo del hechizo.")
	if not NoteData.is_valid_name(root_note):
		problems.append("Nota raiz invalida: '%s'." % root_note)
	match challenge_type:
		ChallengeType.SCALE:
			if target_notes.is_empty():
				problems.append("Una escala necesita target_notes.")
		ChallengeType.INTERVAL:
			if target_notes.size() != 1:
				problems.append("Un intervalo necesita exactamente 1 nota objetivo.")
		ChallengeType.RHYTHM:
			if rhythm_beats.is_empty():
				problems.append("Un patron ritmico necesita rhythm_beats.")
			for b in rhythm_beats:
				if b < 0.0 or b >= float(beats_per_bar):
					problems.append("Beat %.2f fuera del compas (0..%d)." % [b, beats_per_bar])
	for n in target_notes:
		if not NoteData.is_valid_name(n):
			problems.append("Nota invalida en target_notes: '%s'." % n)
	if acceptable_ms < tolerance_ms:
		problems.append("acceptable_ms debe ser >= tolerance_ms.")
	return problems


## Notacion de un patron ritmico con separacion de compases, sobre la rejilla
## de SEMICORCHEAS (paso = 0.25 pulsos): emite ♬ (par de semicorcheas), ♫ (par
## de corcheas), ♩ (negra), ♪ (corchea) y · (silencio), uniendo haz de
## corcheas/semicorcheas encadenadas (las duplas de corcheas solo dentro del
## mismo pulso; dos corcheas en pulsos distintos van como glifos sueltos).
## Extraida de SpellCastOverlay para que el
## repertorio y el editor de patrones usen la MISMA notacion que la partitura
## del reto (regla de fidelidad de las rondas 22 y 38).
static func notation(beats: Array[float], beats_per_bar: int, repeat: int) -> String:
	var bars: Array[String] = []
	var spb := 4   # semicorcheas por pulso (rejilla de 16avas)
	for bar in repeat:
		var n_steps := beats_per_bar * spb
		# Golpes en la rejilla de semicorcheas (paso = 0.25 pulsos).
		var steps: Array[int] = []
		for b in beats:
			var s := int(round(float(b) * spb))
			if s >= 0 and s < n_steps:
				steps.append(s)
		steps.sort()
		# Duracion de cada nota: hasta el siguiente golpe o el fin del pulso.
		var notes: Array[Dictionary] = []
		for i in steps.size():
			var st := steps[i]
			var next_s := n_steps
			if i + 1 < steps.size():
				next_s = steps[i + 1]
			var beat_end := (int(st / spb) + 1) * spb
			var note_dur := maxi(mini(next_s, beat_end) - st, 1)
			notes.append({"start": st, "dur": note_dur})
		var parts: Array[String] = []
		var ni := 0
		var s := 0
		while s < n_steps:
			if ni < notes.size() and notes[ni]["start"] == s:
				var dur: int = notes[ni]["dur"]
				# Par de semicorcheas encadenadas -> ♬.
				if dur == 1 and ni + 1 < notes.size() and notes[ni + 1]["start"] == s + 1 and notes[ni + 1]["dur"] == 1:
					parts.append("♬")
					s += 2
					ni += 2
					continue
				# Par de corcheas encadenadas -> ♫. Solo dentro del MISMO pulso:
				# dos corcheas en pulsos distintos son grupos separados y cada grupo
				# se escribe con sus propios glifos (ronda 43: "Silencio entre
				# nubes" = ♫ · ♬♪ ♪♬, no una dupla que cruce el pulso 3-4).
				if dur == 2 and ni + 1 < notes.size() and notes[ni + 1]["start"] == s + 2 \
						and notes[ni + 1]["dur"] == 2 and int(s / spb) == int((s + 2) / spb):
					parts.append("♫")
					s += 4
					ni += 2
					continue
				# Nota suelta.
				if dur == 1:
					parts.append("♪")   # semicorchea aislada (sin glifo propio)
				elif dur == 2:
					parts.append("♪")
				else:
					parts.append("♩")
				s += dur
				ni += 1
				continue
			# Silencio: un punto por cada pulso de silencio.
			var next_start := n_steps
			if ni < notes.size():
				next_start = notes[ni]["start"]
			var run := next_start - s
			parts.append("·".repeat(maxi(1, int(round(float(run) / spb)))))
			s += run
		bars.append(" ".join(parts))
	return " | ".join(bars)


## Grupos de vigas para la partitura: marcas dentro del MISMO pulso que suman
## <= 1.0. Devuelve Array[Dictionary] {bi, bj, sum} (marcas [bi..bj-1]);
## sum==1.0 -> viga simple, sum==0.5 con duraciones de 0.25 -> doble viga.
## La UI y las pruebas usan SIEMPRE esta función (fuente única de verdad).
static func beam_groups(positions: PackedFloat64Array, durs: PackedFloat64Array) -> Array:
	var groups: Array[Dictionary] = []
	var bi := 0
	while bi < positions.size():
		var bj := bi + 1
		var sum := durs[bi]
		while bj < positions.size() \
				and floori(positions[bj]) == floori(positions[bi]) \
				and sum + durs[bj] <= 1.0 + 0.01:
			sum += durs[bj]
			bj += 1
		if bj - bi >= 2:
			groups.append({"bi": bi, "bj": bj, "sum": sum})
		bi = bj
	return groups


## Resumen de una linea para el registro/depuracion.
func as_text() -> String:
	match challenge_type:
		ChallengeType.RHYTHM:
			return "%s [%s] %d BPM, patron %s" % [title, type_label(challenge_type), int(bpm), str(rhythm_beats)]
		ChallengeType.INTERVAL:
			return "%s [%s] %s -> %s (%s)" % [
				title, type_label(challenge_type), root_note, target_notes[0],
				NoteData.describe_interval(root_note, target_notes[0]),
			]
		_:
			return "%s [%s] %s" % [title, type_label(challenge_type), ", ".join(target_notes)]
