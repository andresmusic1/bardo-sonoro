extends Node
## Musica de fondo (autoload MusicPlayer): menu.mp3 en bucle perfecto como
## pista global (titulo/baseline); cada bosque cambia a su pista B1..B6 via
## play_zone_music al cargar la zona. Base -12 dB;
## durante un minijuego (retos de notes/ritmo/patrones) se "agacha" a -40 dB,
## prácticamente inaudible, para que el metrónomo y las notas queden solos
## (regla de silencio de los minijuegos de oído). El nivel vuelve a -12 dB al
## cerrar el reto. El menu de pausa enciende/apaga la musica y el estado se
## guarda en la partida. En headless se reproduce sin dispositivo de audio.

const MENU_PATH := "res://resources/musica/menu.mp3"
const BASE_DB := -12.0
## -40 dB sobre la base de -12: la banda baja 28 dB durante el minijuego,
## apenas se percibe (petición de la ronda 23: "que no se escuche practicamente").
const DUCK_DB := -40.0
const FADE_IN := 3.0
const FADE_OUT := 0.5

## En false, play_music() no hace nada y set_duck() no toca el volumen.
var enabled := true

var _player: AudioStreamPlayer
var _fade_tween: Tween
## Ruta de la pista que suena ahora (menu.mp3 o musica_N.mp3 del bosque).
var _current_path := ""


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -60.0
	add_child(_player)


## Arranca el fondo global (menu.mp3) en bucle con fundido de entrada (no
## repite si ya suena esa pista).
func play_music() -> void:
	if not enabled:
		return
	if _current_path != MENU_PATH:
		_use_stream(MENU_PATH)
	if _player.is_playing():
		return
	_player.play()
	_fade_to(BASE_DB, FADE_IN)


## Cambia el fondo a la pista del bosque `path` (musica_1..musica_6). Si path
## esta vacio o esa pista ya suena, no hace nada. Fundido corto al cambiar.
func play_zone_music(path: String) -> void:
	if not enabled or path == "" or path == _current_path:
		return
	_use_stream(path)
	_player.stop()
	_player.play()
	_fade_to(BASE_DB, 0.8)


## Carga `path` en bucle y lo deja como pista actual.
func _use_stream(path: String) -> void:
	_current_path = path
	var stream: AudioStreamMP3 = load(path)
	stream.loop = true
	_player.stream = stream


## Silencia y detiene (toggle del menu de pausa).
func stop_music() -> void:
	if _player.is_playing():
		_fade_to(-60.0, FADE_OUT)
		_fade_tween.tween_callback(_player.stop)


## Enciende/apaga la musica y reproduce el efecto inmediato.
func set_enabled(on: bool) -> void:
	enabled = on
	if on:
		play_music()
	else:
		stop_music()


## Sube o baja el volumen para no tapar el metronomo/notas de un reto.
func set_duck(duck: bool) -> void:
	if not enabled or not _player.is_playing():
		return
	_fade_to(DUCK_DB if duck else BASE_DB, 0.35)


func _fade_to(target_db: float, time: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	var v := _player.volume_db
	if is_inf(v):
		v = -60.0
	_player.volume_db = maxf(v, -60.0)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_player, "volume_db", target_db, time)
