extends Node
## Prueba de cabeza para la Fase 5: guardado, pantalla de titulo, NPCs y
## dialogos. Verifica el ciclo: guardar -> leer -> titulo -> NPCs -> dialogo.

var fail := false

func _ready() -> void:
	SaveSystem.enabled = true  # este smoke PROBANDO el guardado; se auto-borra al terminar
	print("PHASE5_SMOKE begin")
	await _test_save_roundtrip()
	await _test_title_flow()
	await _test_npcs()
	await _test_dialogue()
	SaveSystem.delete_save()
	print("PHASE5_SMOKE PASS=", not fail)
	get_tree().quit(0 if not fail else 1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		fail = true
		push_error("SMOKE FAIL: %s" % label)


## Guardar -> leer: el disco conserva zona y retos. (Deja el guardado puesto
## para la prueba del titulo; se borra al final.)
func _test_save_roundtrip() -> void:
	SaveSystem.delete_save()
	_check(not SaveSystem.has_save(), "sin guardado al inicio")

	# Guardado de construccion anterior (sin sello de build): es el fantasma
	# de "bosques ya resueltos". Debe ser invisible y borrarse al intentar cargar.
	var old := ConfigFile.new()
	old.set_value("partida", "zona", 0)
	old.set_value("partida", "resueltos", [2, 3, 6, 8])
	old.save(SaveSystem.SAVE_PATH)
	_check(not SaveSystem.has_save(), "guardado viejo sin sello es invisible")
	_check(SaveSystem.load_game().is_empty(), "guardado viejo se descarta")
	_check(not SaveSystem.has_save(), "guardado viejo borrado del disco")

	SaveSystem.save_game(1, [1, 2, 3, 4, 5])
	_check(SaveSystem.has_save(), "guardado existe tras save_game")
	var data := SaveSystem.load_game()
	_check(int(data.get("zona", -1)) == 1, "zona guardada")
	var ids: Array = data.get("resueltos", [])
	_check(ids.size() == 5, "5 retos guardados")
	var stats_json := JSON.stringify([{"id": 3, "max_abs_ms": 12.5, "pct": 100, "rank": "Tempo Perfecto ✦"}])
	SaveSystem.save_game(1, [1, 2, 3, 4, 5], stats_json)
	_check(String(SaveSystem.load_game().get("rango_stats", "")) == stats_json, "rangos de ritmo sobreviven al guardado")


## Titulo: "continuar" solo habilita cuando hay guardado, y la carga pendiente
## llega limpia a GameMain via take_pending_load.
func _test_title_flow() -> void:
	var title: TitleScreen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame

	_check(not title._btn_continue.disabled, "continuar habilitado con guardado")
	_check(title._title.text.contains("BARDO SONORO"), "titulo visible")

	title._refresh_continue()
	SaveSystem.delete_save()
	title._refresh_continue()
	_check(title._btn_continue.disabled, "continuar deshabilitado sin guardado")

	# Simular el "Continuar" sin cambiar de escena: pending -> take.
	SaveSystem.pending_load = SaveSystem.load_game()
	_check(SaveSystem.pending_load.is_empty(), "sin pending si no hay guardado")
	SaveSystem.save_game(1, [1, 2, 3, 4, 5])
	SaveSystem.pending_load = SaveSystem.load_game()
	SaveSystem.pending_load["zona"] = 1
	var pending := SaveSystem.take_pending_load()
	_check(not pending.is_empty(), "pending_load entregado al continuar")
	_check(int(pending.get("zona", -1)) == 1, "pending trae la zona guardada")
	_check(SaveSystem.pending_load.is_empty(), "pending se limpia tras take")

	title.queue_free()
	await get_tree().process_frame


## Cada zona declara NPCs validos y el mapa los construye al cargarla.
func _test_npcs() -> void:
	for zone: ZoneData in _zones():
		for key: String in zone.npcs:
			var data: NpcData = zone.npcs[key]
			_check(data != null, "NPC %s en %s" % [key, zone.zone_name])
			if data != null:
				_check(not data.display_name.is_empty(), "NPC %s tiene nombre" % key)
				_check(not data.lines.is_empty(), "NPC %s tiene lineas" % key)

	var game: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(game)
	for i in 6:
		await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("npcs").size() == 1, "1 NPC en el valle")

	var npc: Node = get_tree().get_nodes_in_group("npcs")[0]
	var sabio: Sprite2D = npc.get_node("SabioArt")
	_check(sabio.texture != null \
		and String(sabio.texture.resource_path).ends_with("sabio_guia.png"), \
		"NPC usa la ilustracion del Sabio")

	# Dialogos verbatim dictados por el usuario (linea 0) + linea de sabio
	# sobre los niveles extra ocultos (linea 1, ronda 45).
	var lira: NpcData = load("res://resources/npcs/maestra_lira.tres")
	var susurra: NpcData = load("res://resources/npcs/susurra.tres")
	var tamborino: NpcData = load("res://resources/npcs/tamborino.tres")
	_check(lira.lines.size() == 2 \
		and lira.lines[0] == "Cuando llegó el Silencio Gris, el corazón del ritmo dejó de latir." \
		and lira.lines[1].contains("nivel"), \
		"Lira: verbatim del Bosque 1 + linea de niveles")
	_check(susurra.lines.size() == 2 \
		and susurra.lines[0] == "Las melodías empezaron a olvidarse y los pájaros dejaron de cantar." \
		and susurra.lines[1].contains("nivel"), \
		"Susurra: verbatim del Bosque 2 + linea de niveles")
	_check(tamborino.lines.size() == 2 \
		and tamborino.lines[0] == "Las escalas se rompieron y las notas ya no encontraban su camino." \
		and tamborino.lines[1].contains("nivel"), \
		"Tamborino: verbatim del Bosque 3 + linea de niveles")

	# Reto melodico propio del Bosque Susurrante (no comparte con el Valle);
	# ronda 45: los ritmos de la zona viven como bonus del bosque 6.
	var bosque: ZoneData = load("res://resources/zones/bosque_susurrante.tres")
	var arpegio: SpellChallengeData = load("res://resources/challenges/arpegio_do_sol.tres")
	_check(bosque.challenge_ids == [10, 0, 0], "Bosque Susurrante: arpegio propio (id 10) + 2 slots procedurales")
	var notas_esperadas: Array[String] = ["Do4", "Mi4", "Sol4", "Do4", "Sol4", "Mi4", "Do4"]
	_check(arpegio.target_notes == notas_esperadas, \
		"Arpegio del Bosque: Do Mi Sol Do Sol Mi Do")
	_check(game.challenges.size() == 20, "El registry de retos tiene 20 entradas")

	# Hint de corcheas en 2 renglones verbatim (dictado por el usuario).
	var corcheas: SpellChallengeData = load("res://resources/challenges/ritmo_corcheas.tres")
	var hint_lines: PackedStringArray = corcheas.hint.split("\n")
	_check(hint_lines.size() == 2 \
		and hint_lines[0] == "Cuatro pulsos ♩ ♫ ♫ ♩: corcheas en los tiempos 2 y 3." \
		and hint_lines[1] == "Escucha el ritmo y despúes del conteo toca con barra espaciadora 2 veces el ritmo.", \
		"Hint de corcheas en 2 renglones verbatim")

	game._load_zone(1)
	for i: int in 6:
		await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("npcs").size() == 1, "1 NPC en las ruinas")

	var gate: Node = game.world.get_node_or_null("Gate")
	_check(gate != null, "hay puerta de viaje en las ruinas")
	if gate != null:
		var part: Sprite2D = gate.get_node("PuertaArt")
		_check(part.texture != null \
			and String(part.texture.resource_path).ends_with("puerta.png"), \
			"puerta usa la ilustracion PNG")

	game.queue_free()
	await get_tree().process_frame


func _zones() -> Array:
	return [
		load("res://resources/zones/valle_adormecido.tres"),
		load("res://resources/zones/ruinas_del_sol.tres"),
		load("res://resources/zones/bosque_susurrante.tres"),
	]


## El overlay avanza con advance() (revelar -> siguiente -> cerrar) y emite
## finished al terminar.
func _test_dialogue() -> void:
	var overlay := DialogueOverlay.new()
	add_child(overlay)
	var data := NpcData.new()
	data.display_name = "Prueba"
	data.lines = ["uno dos tres", "cuatro"]
	overlay.open(data)
	_check(overlay.is_open(), "dialogo abierto")

	var done := [false]
	overlay.finished.connect(func() -> void: done[0] = true)
	# 2 lineas x (revelar + pasar) = 4 avances; el ultimo cierra.
	for i in 4:
		overlay.advance()
	_check(done[0], "finished al terminar las lineas")
	_check(not overlay.is_open(), "dialogo cerrado")

	overlay.open(data)
	overlay.close()
	_check(not overlay.is_open(), "close() cierra de golpe")
	overlay.queue_free()
