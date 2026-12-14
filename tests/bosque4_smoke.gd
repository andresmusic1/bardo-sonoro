extends Node

## Smoke de la zona 4 "El Bosque de las Notas Danzantes" (ronda 36):
## verifica que el recurso de zona carga, su grilla 27x15 esta bien marcada
## (borde W, puerta X, aparicion P y los 4 portales 1..4), que sus 4 retos
## nuevos (2 de ritmo + 2 de escala, max_errors 2) son validos y que al
## cargar la zona en el mundo existen los 4 portales, la puerta y el NPC.

var _pass := 0
var _fail := 0

const ZONE_PATH := "res://resources/zones/bosque_notas_danzantes.tres"
const ZONE_NAME := "El Bosque de las Notas Danzantes"

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	# --- Recurso de zona ---
	var zone: ZoneData = load(ZONE_PATH)
	_mark("zone_name", zone.zone_name == ZONE_NAME)
	_mark("card_bosque4", zone.card == "res://assets/cards/bosque_4.png")
	_mark("grid_filas_15", zone.grid.size() == 15)
	var ancho_ok := true
	var joined := ""
	for row in zone.grid:
		if row.length() != 27:
			ancho_ok = false
		joined += row
	_mark("grid_ancho_27", ancho_ok)
	_mark("grid_borde_sup", zone.grid[0] == "W".repeat(27))
	_mark("grid_borde_inf", zone.grid[14] == "W".repeat(27))
	_mark("grid_tiene_X", joined.contains("X"))
	_mark("grid_tiene_P", joined.contains("P"))
	for d in ["1", "2", "3", "4"]:
		_mark("grid_tiene_" + d, joined.contains(d))
	_mark("challenge_ids_4", zone.challenge_ids.size() == 4)
	_mark("challenge_ids_proc", zone.challenge_ids.size() == 4 and zone.challenge_ids[0] == 0
		and zone.procedural_keys == [0, 1])
	# Ronda 57: el ultimo reto melodico de Danzantes es sube_y_baja (id 7).
	_mark("challenge_ids_ultimo", zone.challenge_ids.size() == 4 and zone.challenge_ids[3] == 7)
	_mark("timbre_arpa", zone.timbre == "arpa")
	_mark("npc_uno", zone.npcs.size() == 1)

	# --- Retos 11..14 (indices 10..13) ---
	_mark("hay_25_retos", gm.challenges.size() == 25)
	var tipos := {}
	for i in range(10, 14):
		var ch = gm.challenges[i]
		var errs = ch.validate()
		_mark("reto_" + str(i + 1) + "_valido", errs.size() == 0)
		if errs.size() > 0:
			print("   retos[", i, "] errores: ", errs)
		tipos[ch.challenge_type] = tipos.get(ch.challenge_type, 0) + 1
		_mark("reto_" + str(i + 1) + "_errs2", ch.max_errors == 2)
	_mark("dos_ritmos", tipos.get(2, 0) == 2)
	_mark("dos_escalas", tipos.get(0, 0) == 2)

	# --- Patron del "Vuelo de semicorcheas": ritmo nuevo + descripcion de arriba ---
	var vuelo = null
	for ch in gm.challenges:
		if ch.title == "Vuelo de semicorcheas":
			vuelo = ch
	_mark("vuelo_existe", vuelo != null)
	if vuelo != null:
		var beats = vuelo.rhythm_beats
		_mark("vuelo_ritmo_6_figuras", beats.size() == 6)
		if beats.size() == 6:
			var esperado := [0.0, 0.25, 0.5, 1.0, 2.0, 2.5]
			var exacto := true
			for i in 6:
				if absf(float(beats[i]) - float(esperado[i])) > 0.001:
					exacto = false
			_mark("vuelo_beats_exactos", exacto)
		# La descripcion (hint) nombra el ritmo: semicorcheas ... silencio.
		_mark("vuelo_hint_ritmo", vuelo.hint.contains("semicorchea") and vuelo.hint.contains("silencio"))
		# Texto del patron (parte superior) con rejilla de semicorcheas: 2 compases.
		var txt: String = gm.overlay._pattern_text(vuelo)
		_mark("vuelo_patron_texto", txt == "♬ ♪ ♩ ♫ · | ♬ ♪ ♩ ♫ ·")

	# --- Regresion: las escalas mayores deben seguir el patron jónico
	# (T-T-S-T-T-T-S). La "Escala de Mi mayor" tenia Sol y Re naturales en vez
	# de Sol# y Re# (2 sostenidos en vez de 4); el patron de intervalos lo
	# detecta en cualquier escala mayor.
	var patron_mayor: Array[int] = [2, 2, 1, 2, 2, 2, 1]
	var escalas_ok := true
	var escalas := 0
	for ch in gm.challenges:
		if int(ch.challenge_type) != 0 or not ch.title.contains("mayor"):
			continue
		escalas += 1
		var midis: Array[int] = []
		for nota in ch.target_notes:
			midis.append(NoteData.to_midi(nota))
		if midis.size() != 8:
			escalas_ok = false
			continue
		for j in range(7):
			if midis[j + 1] - midis[j] != patron_mayor[j]:
				escalas_ok = false
	_mark("escalas_patron_mayor", escalas_ok and escalas >= 2)
	# Correccion puntual del reporte: Mi mayor con sus 4 sostenidos.
	var esperadas_mi: Array[String] = ["Mi4", "Fa#4", "Sol#4", "La4", "Si4", "Do#5", "Re#5", "Mi5"]
	var mi_mayor_ok := false
	for ch in gm.challenges:
		if ch.title == "Escala de Mi mayor":
			mi_mayor_ok = ch.target_notes == esperadas_mi
	_mark("mi_mayor_4_sostenidos", mi_mayor_ok)

	# --- Carga la zona 4 en el mundo ---
	gm._load_zone(3)
	await get_tree().process_frame
	_mark("mundo_zona4", gm._zone_index == 3)
	_mark("cuatro_portales", gm._portals.size() == 4)
	_mark("spawn_valido", gm.world.spawn_point != Vector2.INF and gm.world.spawn_point.y > 0.0)
	_mark("puerta_base_y", is_finite(gm.world.gate_base_y) and gm.world.gate_base_y > 0.0)
	_mark("puerta_center_x", is_finite(gm.world.gate_center_x) and gm.world.gate_center_x > 0.0)
	var npcs = gm.world.get_tree().get_nodes_in_group("npcs")
	_mark("npc_en_mundo", npcs.size() >= 1)
	# Timbre de zona aplicado al reproductor.
	_mark("timbre_aplicado", gm.audio.get_timbre() == "arpa")

	# --- Teclado adaptado a la escalera y sonido horneado (ronda 37) ---
	for i in range(10, 14):
		var ch2 = gm.challenges[i]
		var seq = ch2.required_note_sequence()
		if seq.is_empty():
			# Ritmo: el teclado no se muestra; el rango por defecto no debe romperse.
			_mark("teclado_ritmo_" + str(i + 1), gm.keyboard_range_for(ch2) == Vector2i(60, 13))
			continue
		var r = gm.keyboard_range_for(ch2)
		_mark("teclado_span_" + str(i + 1), r.y >= 1 and r.y <= 15)
		var cubre := true
		for nota in seq:
			var m := NoteData.to_midi(nota)
			if m < r.x or m >= r.x + r.y:
				cubre = false
		_mark("teclado_cubre_" + str(i + 1), cubre)
		# Cada nota de la escalera debe tener WAV horneado para el timbre de la
		# zona (arpa); si falta, cae al sintetizador y la calidad suena desigual.
		var wavs := true
		for nota in seq:
			if not ResourceLoader.exists("res://assets/audio/notes/arpa/" + nota + ".wav"):
				wavs = false
		_mark("wavs_arpa_" + str(i + 1), wavs)
	# La "Escala de Sol mayor" debe mostrar exactamente Sol4..Sol5 (peticion
	# del usuario: el teclado ya no puede quedarse en Do..Do).
	var r_sol = gm.keyboard_range_for(gm.challenges[12])
	_mark("sol_desde_Sol4", r_sol.x == NoteData.to_midi("Sol4"))
	_mark("sol_hasta_Sol5", r_sol.y == 13 and r_sol.x + r_sol.y - 1 == NoteData.to_midi("Sol5"))
	# El teclado reconstruye sus teclas con el rango del reto.
	gm.keyboard.set_range(r_sol.x, r_sol.y)
	_mark("teclas_construidas", gm.keyboard._buttons.size() == r_sol.y)
	_mark("tecla_Sol5_existe", gm.keyboard._buttons.has("Sol5"))

	print("BOSQUE4 PASS=", _pass, " of ", _pass + _fail, " ok=", _fail == 0)
	get_tree().quit()

func _mark(nombre: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("SMOKE FAIL: ", nombre)