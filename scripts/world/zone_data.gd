class_name ZoneData
extends Resource
## Descripcion de una zona del mundo: nombre, cuadrícula ASCII, que retos
## asigna a cada portal (indice dentro del array `challenges` de GameMain)
## y la paleta de colores con la que se generan sus texturas de tile.
## Leyenda de la cuadrícula:
##   W muro · . suelo · P aparicion del bardo · X puerta a otra zona
##   1..9 portal (el numero elige challenge_ids[numero-1])

@export var zone_name: String = ""
## Nombres alternativos por nivel pedagógico (clave: iniciacion|basico|
## intermedio|avanzado). Sobrescriben zone_name al mostrar la zona; la imagen
## de fondo (card) no cambia entre niveles.
@export var zone_names: Dictionary = {}
@export var grid: Array[String] = []
@export var challenge_ids: Array[int] = []
## Claves de portal (0-based, indice dentro de challenge_ids) que son slots de
## ritmo PROCEDURAL: en vez de un .tres, game_main genera el patron con
## RhythmEngine usando la config (nivel, bosque=indice de zona+1, minijuego).
## El challenge_ids en esa posicion es un marcador ignorado.
@export var procedural_keys: Array[int] = []
## Celda (indice 0-based de portal) que abre la galeria BONUS de ritmos del
## bosque 6 (los 10 ritmos clasicos). -1 = sin galeria. Oculta tras el Tempo
## Perfecto procedural; no cuenta para la victoria.
@export var bonus_portal_cell: int = -1
## Retos secretos: sus portales solo aparecen cuando el jugador cumple la
## condicion maestra (hoy: todos los ritmos con desvio maximo <= 20 ms).
## No cuentan para la meta total de hechizos.
@export var hidden_challenge_ids: Array[int] = []
## Timbre de instrumento que suena en esta zona ("lira", "flauta", "campana" o "arpa"):
## lo usa NoteAudioPlayer al cargar la zona para darle identidad sonora.
@export var timbre: String = "lira"
## Imagen de carta de zona (el bosque ilustrado) que se muestra al llegar.
@export var card: String = ""
## Pista de musica de fondo de esta zona (res://...mp3). "" = se queda con la
## pista global (menu.mp3). La usa MusicPlayer.play_zone_music al cargar.
@export var music: String = ""

@export_group("Puerta de viaje")
## Escala del PNG de puerta (lado original 1254 px) sobre el mundo de 48 px.
## 0.0957 -> 120 px de alto, coherente con el bardo (108) y la tarjeta (150).
@export var gate_art_scale: float = 0.0957
## Desplazamiento del dibujo de la puerta respecto al centro de su celda, en
## pixeles de mundo. Sirve para calzarla sobre la puerta dibujada en la carta:
## en Ruinas del Sol la abertura ilustrada queda por encima de la celda andable.
@export var gate_art_offset: Vector2 = Vector2(0, -6)

@export var floor_color: Color = Color(0.115, 0.13, 0.2)
@export var wall_color: Color = Color(0.23, 0.26, 0.4)
@export var accent_color: Color = Color(0.32, 0.35, 0.52)

@export_group("NPCs")
## Celdas con bardo NPC: clave "x,y" (coordenada de la cuadrícula) y valor
## NpcData (nombre, frases del diálogo y color de túnica).
@export var npcs: Dictionary = {}
