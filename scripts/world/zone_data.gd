class_name ZoneData
extends Resource
## Descripcion de una zona del mundo: nombre, cuadrícula ASCII, que retos
## asigna a cada portal (indice dentro del array `challenges` de GameMain)
## y la paleta de colores con la que se generan sus texturas de tile.
## Leyenda de la cuadrícula:
##   W muro · . suelo · P aparicion del bardo · X puerta a otra zona
##   1..9 portal (el numero elige challenge_ids[numero-1])

@export var zone_name: String = ""
@export var grid: Array[String] = []
@export var challenge_ids: Array[int] = []
## Retos secretos: sus portales solo aparecen cuando el jugador cumple la
## condicion maestra (hoy: todos los ritmos con desvio maximo <= 20 ms).
## No cuentan para la meta total de hechizos.
@export var hidden_challenge_ids: Array[int] = []
## Timbre de instrumento que suena en esta zona ("lira", "flauta" o "campana"):
## lo usa NoteAudioPlayer al cargar la zona para darle identidad sonora.
@export var timbre: String = "lira"
## Imagen de carta de zona (el bosque ilustrado) que se muestra al llegar.
@export var card: String = ""

@export var floor_color: Color = Color(0.115, 0.13, 0.2)
@export var wall_color: Color = Color(0.23, 0.26, 0.4)
@export var accent_color: Color = Color(0.32, 0.35, 0.52)

@export_group("NPCs")
## Celdas con bardo NPC: clave "x,y" (coordenada de la cuadrícula) y valor
## NpcData (nombre, frases del diálogo y color de túnica).
@export var npcs: Dictionary = {}
