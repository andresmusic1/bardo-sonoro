class_name RhythmForestConfig
extends Resource
## Configuración de UN minijuego de ritmo procedural (ampliación ronda 45).
## Un recurso .tres por minijuego: 4 niveles × 6 bosques × 2 minijuegos = 48.
## El motor único (RhythmEngine) lee esta config y genera patrones de 4/4 que
## suman exactamente 16 unidades de semicorchea. La pedagogía vive aquí, no en
## el código: añadir figuras o bosques = añadir/ajustar .tres.

@export var nivel: String = "iniciacion"   # iniciacion|basico|intermedio|avanzado
@export var bosque: int = 1                # 1..6
@export var minijuego: int = 1             # 1..2
@export var title: String = ""             # Nombre visible del minijuego
@export_multiline var hint: String = ""    # Pista pedagógica

@export_group("Tempo y flujo")
@export_range(30, 240) var bpm_min: int = 65
@export_range(30, 240) var bpm_max: int = 85
@export_range(0, 8) var count_in_beats: int = 4
@export_range(1, 4) var repeat_bars: int = 2   # pasadas del patrón por sesión

@export_group("Evaluación")
@export_range(20.0, 500.0) var tolerance_ms: float = 130.0
@export_range(20.0, 900.0) var acceptable_ms: float = 220.0
@export_range(0.0, 1.0) var required_accuracy: float = 0.60

@export_group("Motor")
## Peso de cada evento al construir el compás. Claves válidas: negra, blanca,
## corchea, corchea_pareja, semicorchea, semicorchea_pareja, sil_negra,
## sil_corchea, sil_semicorchea. Las duraciones son fijas en el motor
## (negra=4, blanca=8, corchea=2, semicorchea=1 unidades; pareja = doble).
@export var weights: Dictionary = {}
## 0..1: cuánto se prefieren los ataques fuera del pulso fuerte (síncopas).
@export_range(0.0, 1.0) var syncopation: float = 0.0
## Nº de ataques (golpes) permitido, inclusive.
@export var density_min: int = 2
@export var density_max: int = 4
## Tope de semicorcheas consecutivas (la regla dura prohíbe 4; 3 = máximo).
@export var max_semiquaver_run: int = 3


## Carga los 48 minijuegos en orden estable (nivel, bosque, minijuego).
static func load_all() -> Array[RhythmForestConfig]:
	var out: Array[RhythmForestConfig] = []
	for nivel in ["iniciacion", "basico", "intermedio", "avanzado"]:
		for b in range(1, 7):
			for m in range(1, 3):
				out.append(load("res://resources/rhythm/%s_b%d_m%d.tres" % [nivel, b, m]))
	return out


## Busca la config de un minijuego concreto (NULL si no existe).
static func find(nivel: String, bosque: int, minijuego: int) -> RhythmForestConfig:
	var path := "res://resources/rhythm/%s_b%d_m%d.tres" % [nivel, bosque, minijuego]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as RhythmForestConfig