extends Node
## SFX globales (Freesound, CC0): un AudioStreamPlayer por evento de interfaz.
## Uso: Sfx.click() / Sfx.success() / Sfx.fail() / Sfx.pickup().
## Los .ogg viven en assets/audio/freesound/ con su .json de atribucion.

const SFX_DIR := "res://assets/audio/freesound/"

## nombre -> [archivo, volumen_db]
## Los SFX de interfaz picocean cerca de 0 dBFS en su .ogg, así que el dB de
## la tabla es casi su volumen absoluto en el juego (banda: pico -12 dBFS).
## Los pasos y la puerta se normalizaron con ffmpeg a pico -3 dBFS (los
## originales sin procesar quedan en raw/): sin eso picoceaban a -26 dBFS y
## con -26 dB de volumen quedaban 40 dB por debajo de la banda (inaudibles).
const SFX_TABLE := {
	"click": ["sfx_ui_click.ogg", -12.0],
	"success": ["sfx_success_sparkle.ogg", -6.0],
	"fail": ["sfx_fail_short.ogg", -8.0],
	"pickup": ["sfx_item_pickup.ogg", -8.0],
	"cast": ["sfx_magic_cast_test.ogg", -10.0],
	## Pasos de hoja, muy suaves: pico absoluto -25 dBFS, al nivel del chime
	## del consejo (que sí se escucha) pero 13 dB bajo la banda.
	"step_a": ["sfx_step_a.ogg", -22.0],
	"step_b": ["sfx_step_b.ogg", -22.0],
	## Chime corto de interaccion (llegar a un sabio / abrir su consejo).
	"talk": ["sfx_interact_chime.ogg", -16.0],
	## Puerta/portal al entrar a un reto: pico absoluto -20 dBFS.
	"door": ["sfx_door_open.ogg", -17.0],
}

## Minimo entre dos pasos (ms): si el jugador cambia de direccion o el FPS
## baja, no se machaca el mismo paso.
const STEP_MIN_GAP_MS := 180

var _step_alternate := false
var _step_last_ms := -100000
## Pasos emitidos (lo lee el smoke para verificar la cadencia del caminar).
var step_calls := 0

## Los SFX de interfaz se pueden apagar desde el menu de pausa sin tocar la
## musica de fondo ni las notas de los retos (apagar: Sfx.enabled = false).
var enabled := true

## nombre -> veces que se disparo. Cuenta tambien en headless, donde el
## play() del AudioStreamPlayer es no-op ( DummyAudioServer ).
var play_calls: Dictionary = {}

var _players: Dictionary = {}


func _ready() -> void:
	for key: String in SFX_TABLE:
		var entry: Array = SFX_TABLE[key]
		var path: String = SFX_DIR + String(entry[0])
		var player := AudioStreamPlayer.new()
		player.name = String(entry[0]).get_basename()
		add_child(player)
		if ResourceLoader.exists(path):
			player.stream = load(path)
		else:
			push_warning("Falta SFX Freesound: %s" % path)
		player.volume_db = float(entry[1])
		_players[key] = player


func play(name: String) -> void:
	if not enabled:
		return
	var player: AudioStreamPlayer = _players.get(name)
	if player == null or player.stream == null:
		return
	play_calls[name] = int(play_calls.get(name, 0)) + 1
	if DisplayServer.get_name() == "headless":
		return   # DummyAudioServer: play() es no-op en headless
	player.play()


## Paso suave al caminar. Alterna dos grabaciones y mueve el tono unas
## centesimas para que la cadencia no suene a maquina de escribir.
## Devuelve true cuando el paso realmente se emite (los smokes lo cuentan,
## porque en headless play() es no-op).
func step() -> bool:
	if not enabled:
		return false
	var name: String = "step_b" if _step_alternate else "step_a"
	var player: AudioStreamPlayer = _players.get(name)
	if player == null or player.stream == null:
		return false
	var now := Time.get_ticks_msec()
	if now - _step_last_ms < STEP_MIN_GAP_MS:
		return false
	_step_last_ms = now
	_step_alternate = not _step_alternate
	step_calls += 1
	player.pitch_scale = 0.96 + randf() * 0.10
	if DisplayServer.get_name() == "headless":
		return true
	player.play()
	return true


func set_enabled(on: bool) -> void:
	enabled = on
	if not on:
		for key: String in _players:
			var player: AudioStreamPlayer = _players[key]
			if player != null:
				player.stop()


func click() -> void:
	play("click")


func success() -> void:
	play("success")


func fail() -> void:
	play("fail")


func pickup() -> void:
	play("pickup")


func cast() -> void:
	play("cast")


## Chime corto de interaccion: el bardo llega a un sabio y va a recibir su
## consejo (lo llama GameMain._open_dialogue).
func talk() -> void:
	play("talk")


## Puerta de reto: el bardo entra por un portal y se abre su minijuego
## (lo llama GameMain._open_challenge).
func door() -> void:
	play("door")


## Sonido disponible? (lo usan los smokes y el menu de opciones).
func has_sfx(name: String) -> bool:
	var player: AudioStreamPlayer = _players.get(name)
	return player != null and player.stream != null
