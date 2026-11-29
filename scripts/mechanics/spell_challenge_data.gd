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
