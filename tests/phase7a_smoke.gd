extends Node
## Prueba de humo headless de la Fase 7A: timbres de instrumento por zona.
## Valida set_timbre/get_timbre del sintetizador (timbres validos, invalido y
## reproduccion sin crash), que las 3 zonas declaren su timbre y que GameMain
## se lo aplique al NoteAudioPlayer al cargar cada zona.

var fail := false

const EXPECTED: Dictionary = {
	"res://resources/zones/valle_adormecido.tres": "lira",
	"res://resources/zones/bosque_susurrante.tres": "flauta",
	"res://resources/zones/ruinas_del_sol.tres": "campana",
}


func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	print("PHASE7A_SMOKE begin")
	await _test_timbres()
	await _test_zone_data()
	await _test_game_main()
	print("SMOKE PASS=", not fail)
	get_tree().quit(0)


func _check(cond: bool, label: String) -> void:
	if not cond:
		fail = true
		push_error("SMOKE FAIL: %s" % label)


## Sintesis: los 3 timbres son validos, el desconocido no cambia nada, y cada
## timbre puede sonar en headless (sin dispositivo de audio) sin crashear.
func _test_timbres() -> void:
	var player := NoteAudioPlayer.new()
	add_child(player)
	await get_tree().process_frame

	_check(player.get_timbre() == "lira", "timbre por defecto es lira")

	var nombres: Array[String] = ["lira", "flauta", "campana"]
	for timbre in nombres:
		_check(player.set_timbre(timbre), "set_timbre('%s') == true" % timbre)
		_check(player.get_timbre() == timbre, "get_timbre() == '%s'" % timbre)
		player.stop_all()
		var ok := player.play_midi(60, 0.4)
		print("SMOKE timbre=", timbre, " play_midi=", ok)
		_check(ok, "play_midi(60, 0.4) con %s" % timbre)
		# Dejar que _process consuma la voz sintetizada del timbre anterior.
		for i in 10:
			await get_tree().process_frame

	player.stop_all()
	_check(not player.set_timbre("kazoo"), "timbre desconocido devuelve false")
	_check(player.get_timbre() == "campana", "timbre desconocido conserva el anterior")
	_check(not player.set_timbre(""), "timbre vacio rechazado")
	_check(player.get_timbre() == "campana", "timbre vacio conserva el anterior")
	print("SMOKE timbres=", nombres, " final=", player.get_timbre())

	player.stop_all()
	player.queue_free()
	await get_tree().process_frame


## Los .tres de zona traen el timbre exacto que pide la tarea.
func _test_zone_data() -> void:
	for path: String in EXPECTED:
		var zone: ZoneData = load(path)
		_check(zone != null, "zona %s cargada" % path)
		if zone != null:
			print("SMOKE zone=", zone.zone_name, " timbre=", zone.timbre)
			_check(zone.timbre == String(EXPECTED[path]), "timbre de %s == %s" % [path, EXPECTED[path]])


## GameMain aplica el timbre de la zona al unico NoteAudioPlayer de la escena.
func _test_game_main() -> void:
	SaveSystem.delete_save()   # arrancar siempre en la zona 0 (valle)
	var game = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(game)
	for i in 8:
		await get_tree().process_frame

	var audio = game.get_node("Systems/NoteAudioPlayer")
	print("SMOKE game_audio_exists=", audio != null)
	_check(audio != null, "GameMain tiene su NoteAudioPlayer")
	if audio == null:
		return
	_check(audio.get_timbre() == "lira", "zona 0 (valle) suena a lira")

	game._load_zone(1)
	await get_tree().process_frame
	print("SMOKE zona1_timbre=", audio.get_timbre())
	_check(audio.get_timbre() == "campana", "zona 1 (ruinas) suena a campana")

	game._load_zone(2)
	await get_tree().process_frame
	print("SMOKE zona2_timbre=", audio.get_timbre())
	_check(audio.get_timbre() == "flauta", "zona 2 (bosque) suena a flauta")

	game.queue_free()
	await get_tree().process_frame
