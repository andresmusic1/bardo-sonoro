extends Node
## Musica de fondo global (autoload MusicPlayer): Soundtrack.mp3 en bucle
## perfecto, acompanando titulo, juego y viajes sin cortes. Base -12 dB;
## durante un reto de notes/ritmo se "agacha" a -24 dB para no tapar el
## metronomo ni las notas (regla de silencio de los minijuegos de oido).
## El menu de pausa enciende/apaga la musica y el estado se guarda en la
## partida. En headless se reproduce sin dispositivo de audio sin crashear.

const STREAM_PATH := "res://assets/audio/soundtrack.mp3"
const BASE_DB := -12.0
const DUCK_DB := -24.0
const FADE_IN := 3.0
const FADE_OUT := 0.5

## En false, play_music() no hace nada y set_duck() no toca el volumen.
var enabled := true

var _player: AudioStreamPlayer
var _fade_tween: Tween


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -60.0
	add_child(_player)


## Arranca el fondo en bucle con fundido de entrada (no repite si ya suena).
func play_music() -> void:
	if not enabled:
		return
	if _player.stream == null:
		var stream: AudioStreamMP3 = load(STREAM_PATH)
		stream.loop = true
		_player.stream = stream
	if _player.is_playing():
		return
	_player.play()
	_fade_to(BASE_DB, FADE_IN)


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
