extends Node

## Prueba headless de los SFX Freesound:
## 1) los .ogg estan importados y son AudioStream
## 2) cada .ogg tiene su .json de atribucion (licencia/autor/duracion)
## 3) el autoload Sfx tiene un reproductor con stream por cada evento
## 4) el overlay de retos tiene enganchados success/fail/click y corre sin crash
## 5) los scripts tocados (overlay, titulo, pausa, game_main) parsean

const SFX_DIR := "res://assets/audio/freesound/"

## evento_en_Sfx | asset
const CASES: Array[String] = [
	"success|sfx_success_sparkle.ogg",
	"fail|sfx_fail_short.ogg",
	"click|sfx_ui_click.ogg",
	"pickup|sfx_item_pickup.ogg",
	"cast|sfx_magic_cast_test.ogg",
	"step_a|sfx_step_a.ogg",
	"step_b|sfx_step_b.ogg",
	"talk|sfx_interact_chime.ogg",
	"door|sfx_door_open.ogg",
]

const PARSE_CHECK: Array[String] = [
	"res://scripts/audio/sfx_player.gd",
	"res://scripts/audio/music_player.gd",
	"res://scripts/ui/spell_cast_overlay.gd",
	"res://scripts/ui/title_screen.gd",
	"res://scripts/ui/pause_menu.gd",
	"res://scripts/main/game_main.gd",
	"res://scripts/player/player.gd",
]


func _ready() -> void:
	SaveSystem.enabled = false   # tests no deben escribir partida.cfg real
	var ok := true

	for entry: String in CASES:
		var parts: PackedStringArray = entry.split("|")
		var sfx_name: String = parts[0]
		var file: String = parts[1]
		var path: String = SFX_DIR + file
		if not ResourceLoader.exists(path):
			print("FAIL falta asset: ", path)
			ok = false
			continue
		var stream: Resource = load(path)
		if stream == null or not (stream is AudioStream):
			print("FAIL stream invalido: ", path)
			ok = false
			continue
		var meta_path: String = path.get_basename() + ".json"
		if not FileAccess.file_exists(meta_path):
			print("FAIL falta atribucion: ", meta_path)
			ok = false
			continue
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if meta == null or not (meta is Dictionary) or not meta.has("license") or not meta.has("username"):
			print("FAIL atribucion incompleta: ", meta_path)
			ok = false
			continue
		if not Sfx.has_sfx(sfx_name):
			print("FAIL Sfx sin stream para: ", sfx_name, " (", path, ")")
			ok = false
			continue
		print("OK sfx: ", sfx_name, " -> ", file, " [", String(meta["license"]),
				" ", String(meta["username"]), " ", "%.2f s" % float(meta.get("duration", 0.0)), "]")

	for path: String in PARSE_CHECK:
		var scr: GDScript = load(path)
		if scr == null or not (scr is GDScript) or not scr.can_instantiate():
			print("FAIL script no parsea: ", path)
			ok = false
		else:
			print("OK script: ", path)

	var overlay_script: GDScript = load("res://scripts/ui/spell_cast_overlay.gd")
	if overlay_script == null:
		print("FAIL no se pudo cargar spell_cast_overlay.gd")
		get_tree().quit(1)
		return

	var overlay: Control = overlay_script.new()
	add_child.call_deferred(overlay)
	await get_tree().process_frame

	for sfx_name: String in ["click", "success", "fail"]:
		if not overlay.call("has_sfx", sfx_name):
			print("FAIL overlay sin acceso a SFX: ", sfx_name)
			ok = false
		overlay.call("_play_sfx", sfx_name)   # debe correr sin crash
	overlay.call("_on_ui_click")
	print("OK hooks overlay: click/success/fail enganchados")

	overlay.queue_free()
	await get_tree().process_frame

	## --- Ronda 23: ducking a -40 dB, pasos al caminar y chime del sabio ---
	if MusicPlayer.DUCK_DB > -38.0:
		print("FAIL ducking de la banda: deberia ser -40 dB, es ", MusicPlayer.DUCK_DB)
		ok = false
	else:
		print("OK ducking: banda agachada a ", MusicPlayer.DUCK_DB, " dB en el minijuego")

	# El chime de interaccion (acercarse a un sabio) corre sin crash.
	Sfx.talk()

	# Un bardo caminando de verdad emite pasos con cadencia.
	Sfx.step_calls = 0
	var walker := Player.new()
	var shape := CollisionShape2D.new()
	shape.shape = CircleShape2D.new()
	walker.add_child(shape)
	add_child.call_deferred(walker)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_press("move_right")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_right")
	var steps := Sfx.step_calls
	walker.queue_free()
	if steps < 2:
		print("FAIL pasos al caminar: ", steps, " en 1 s de walking")
		ok = false
	else:
		print("OK pasos al caminar: ", steps, " en 1 s (cadencia ", Player.STEP_INTERVAL, " s)")

	# El gap minimo evita machacar el paso (cambio de direccion, FPS bajos).
	await get_tree().create_timer(0.3).timeout   # deja pasar el ultimo paso del walking
	Sfx.step_calls = 0
	var first := Sfx.step()
	var second := Sfx.step()
	if not first or second:
		print("FAIL gap minimo de pasos (first=", first, ", second=", second, ")")
		ok = false
	else:
		print("OK gap minimo: 1 paso por frame, el siguiente espera ", Sfx.STEP_MIN_GAP_MS, " ms")

	# Con "Sonido: OFF" no deben salir pasos ni chimes.
	Sfx.set_enabled(false)
	Sfx.step_calls = 0
	Sfx.play_calls.clear()
	Sfx.step()
	Sfx.talk()
	Sfx.door()
	if Sfx.step_calls != 0 or not Sfx.play_calls.is_empty():
		print("FAIL pasos/chimes/puerta con Sonido OFF: ", Sfx.play_calls)
		ok = false
	else:
		print("OK Sonido OFF: sin pasos, chimes ni puertas")
	Sfx.set_enabled(true)

	## --- Ronda 24: nivel de los pasos y puerta de reto enganchada ---
	# Los .ogg de pasos se normalizaron a pico -3 dBFS; con un volumen mas
	# bajo que -24 dB vuelven a quedar invisibles bajo la banda (-12 dBFS).
	for step_name: String in ["step_a", "step_b"]:
		var vol := float(Sfx.SFX_TABLE[step_name][1])
		if vol < -24.0:
			print("FAIL nivel de ", step_name, ": ", vol, " dB (quedan inaudibles)")
			ok = false
		else:
			print("OK nivel ", step_name, ": ", vol, " dB sobre un pico normalizado")

	# El juego real abre la puerta al entrar al portal y al viajar de zona.
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child.call_deferred(gm)
	await get_tree().process_frame
	await get_tree().process_frame
	Sfx.play_calls.clear()
	gm.call("_travel_next")
	if int(Sfx.play_calls.get("door", 0)) < 1:
		print("FAIL viajar de zona no suena a puerta")
		ok = false
	await get_tree().create_timer(1.8).timeout   # termina el fundido de viaje
	gm.set("_traveling", false)
	# Ojo: el viaje LIBERO los portales anteriores y creo estos nuevos.
	var portals: Array = gm.get("_portals")
	if portals.is_empty():
		print("FAIL el juego no genero portales")
		ok = false
	else:
		var portal: ChallengePortal = portals[0]
		gm.set("_active_portal", null)
		var player_node: CharacterBody2D = gm.get_node("Player")
		player_node.enabled = true
		gm.call("_open_challenge", portal)
		if int(Sfx.play_calls.get("door", 0)) < 2:
			print("FAIL entrar al portal no suena a puerta (play_calls=", Sfx.play_calls, ")")
			ok = false
		else:
			print("OK puerta de reto: viaje + portal disparan Sfx.door() (",
					Sfx.play_calls, ")")
		if int(Sfx.play_calls.get("cast", 0)) < 1:
			print("FAIL el reto no dispara el cast")
			ok = false
		gm.call("_close_challenge")
		await get_tree().process_frame
		gm.queue_free()
		await get_tree().process_frame

	print("PASS SFX Freesound" if ok else "FAIL SFX Freesound")
	get_tree().quit(0 if ok else 1)
