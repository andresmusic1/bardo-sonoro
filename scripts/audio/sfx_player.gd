extends Node
## SFX globales (Freesound, CC0): un AudioStreamPlayer por evento de interfaz.
## Uso: Sfx.click() / Sfx.success() / Sfx.fail() / Sfx.pickup().
## Los .ogg viven en assets/audio/freesound/ con su .json de atribucion.

const SFX_DIR := "res://assets/audio/freesound/"

## nombre -> [archivo, volumen_db]
const SFX_TABLE := {
	"click": ["sfx_ui_click.ogg", -12.0],
	"success": ["sfx_success_sparkle.ogg", -6.0],
	"fail": ["sfx_fail_short.ogg", -8.0],
	"pickup": ["sfx_item_pickup.ogg", -8.0],
	"cast": ["sfx_magic_cast_test.ogg", -10.0],
}

## Los SFX de interfaz se pueden apagar desde el menu de pausa sin tocar la
## musica de fondo ni las notas de los retos (apagar: Sfx.enabled = false).
var enabled := true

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
	if DisplayServer.get_name() == "headless":
		return   # DummyAudioServer: play() es no-op en headless
	player.play()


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


## Sonido disponible? (lo usan los smokes y el menu de opciones).
func has_sfx(name: String) -> bool:
	var player: AudioStreamPlayer = _players.get(name)
	return player != null and player.stream != null
