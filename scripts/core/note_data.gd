class_name NoteData
extends RefCounted
## Utilidad sin estado (no es un nodo): convierte entre los nombres latinos
## que ve el jugador ("Do4"), el indice de semitono (0 = Do ... 11 = Si) y la
## nota MIDI para calculos exactos y sintesis. Convencion: MIDI = (octava+1)*12 + semitono.

const BASE_MIDI: int = 60  # Do4 = MIDI 60 (referencia de "Bardo Sonoro")

const NATURAL_SEMITONE: Dictionary = {
	"Do": 0, "Re": 2, "Mi": 4, "Fa": 5, "Sol": 7, "La": 9, "Si": 11,
}

## Orden ascendente de los 12 semitonos con la grafia latina del juego.
const SEMITONE_NAMES: Array[String] = [
	"Do", "Do#", "Re", "Re#", "Mi", "Fa", "Fa#", "Sol", "Sol#", "La", "La#", "Si",
]

## Nombres pedagogicos de los intervalos por cantidad de semitonos.
const INTERVAL_NAMES: Dictionary = {
	0: "unisono", 1: "2da menor", 2: "2da mayor", 3: "3ra menor", 4: "3ra mayor",
	5: "4ta justa", 6: "tritono", 7: "5ta justa", 8: "6ta menor", 9: "6ta mayor",
	10: "7ma menor", 11: "7ma mayor", 12: "8va justa",
}


## "Do4" -> 60, "Sol4" -> 67, "Sib4" -> 70 (acepta bemoles). -1 si es invalido.
static func to_midi(note_name: String) -> int:
	var re := RegEx.create_from_string("^(Do|Re|Mi|Fa|Sol|La|Si)(#|b)?(\\d+)$")
	var m := re.search(note_name.strip_edges())
	if m == null:
		return -1
	var semitones: int = int(NATURAL_SEMITONE[m.get_string(1)])
	match m.get_string(2):
		"#":
			semitones += 1
		"b":
			semitones -= 1
	var octave := int(m.get_string(3))
	return (octave + 1) * 12 + semitones


## 60 -> "Do4" (siempre con sostenidos en la visualizacion interna).
static func from_midi(midi: int) -> String:
	var octave := int(midi / 12) - 1
	return SEMITONE_NAMES[posmod(midi, 12)] + str(octave)


## Frecuencia en Hz (La4 = 440).
static func frequency_hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


static func is_valid_name(note_name: String) -> bool:
	return to_midi(note_name) >= 0


## Diferencia en semitonos entre dos notas (positiva si b es mas aguda).
static func interval_semitones(a: String, b: String) -> int:
	return to_midi(b) - to_midi(a)


## Etiqueta legible del intervalo ("Do4" y "Sol4" -> "5ta justa").
static func describe_interval(a: String, b: String) -> String:
	var d := interval_semitones(a, b)
	if INTERVAL_NAMES.has(d):
		return String(INTERVAL_NAMES[d])
	return String(INTERVAL_NAMES.get(posmod(d, 12), "?"))
