extends Node

## Smoke de las zonas 5 y 6 (Bosque del Santuario Espiral y Bosque de los
## Jardines Flotantes): recursos de zona y reto, grillas 27x15, retos 15..20
## validos (2 escalas + 4 ritmos transcritos de las particiones del usuario),
## teclado con bemoles para Fa mayor y carga de ambas zonas en el mundo.

var _pass := 0
var _fail := 0

const Z5 := "res://resources/zones/bosque_santuario_espiral.tres"
const Z6 := "res://resources/zones/bosque_jardines_flotantes.tres"

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	# --- Recursos de zona ---
	var z5: ZoneData = load(Z5)
	_mark("z5_nombre", z5.zone_name == "Bosque del Santuario Espiral")
	_mark("z5_card", z5.card == "res://assets/cards/bosque_5.png")
	var z6: ZoneData = load(Z6)
	_mark("z6_nombre", z6.zone_name == "Bosque de los Jardines Flotantes")
	_mark("z6_card", z6.card == "res://assets/cards/bosque_6.png")
	for z in [z5, z6]:
		var tag: String = "5" if z == z5 else "6"
		var joined := ""
		var ancho := true
		for row in z.grid:
			if row.length() != 27:
				ancho = false
			joined += row
		_mark("grid_15x27_" + tag, z.grid.size() == 15 and ancho)
		_mark("grid_borde_" + tag, z.grid[0] == "W".repeat(27) and z.grid[14] == "W".repeat(27))
		_mark("grid_X_" + tag, joined.contains("X"))
		# Ronda 58: zonas 5 y 6 tienen 2 slots procedurales de ritmo (4 y 5 portals)
		var expected_ids: int = 4 if tag == "5" else 5
		_mark("ids_tres_" + tag, z.challenge_ids.size() == expected_ids)
		for d in ["1", "2", "3", "4"]:
			_mark("grid_portal%s_%s" % [tag, d], joined.contains(d))
	_mark("z5_timbre", z5.timbre == "campana")
	_mark("z6_timbre", z6.timbre == "arpa")
	_mark("z5_npc", z5.npcs.size() == 1)
	_mark("z6_npc", z6.npcs.size() == 1)

	# --- Retos 15..20 (indices 14..19) ---
	_mark("hay_20_retos", gm.challenges.size() == 20)
	for i in range(14, 20):
		var ch = gm.challenges[i]
		var errs = ch.validate()
		_mark("reto_%d_valido" % (i + 1), errs.size() == 0)
		if errs.size() > 0:
			print("   retos[", i, "] errores: ", errs)
		_mark("reto_%d_errs2" % (i + 1), ch.max_errors == 2)
	_mark("dos_escalas_nuevas", int(gm.challenges[14].challenge_type) == 0 and int(gm.challenges[15].challenge_type) == 0)
	_mark("cuatro_ritmos_nuevos", int(gm.challenges[16].challenge_type) == 2 and int(gm.challenges[19].challenge_type) == 2)

	# --- Escalas: patron ionico T-T-S-T-T-T-S ---
	var patron: Array[int] = [2, 2, 1, 2, 2, 2, 1]
	var la: Array[int] = []
	for nota in gm.challenges[14].target_notes:
		la.append(NoteData.to_midi(nota))
	var la_ok: bool = la.size() == 8 and la[0] == NoteData.to_midi("La4") and la[7] == NoteData.to_midi("La5")
	for j in range(7):
		if la_ok and la[j + 1] - la[j] != patron[j]:
			la_ok = false
	_mark("la_mayor_ionica", la_ok)
	var fa: Array[int] = []
	for nota in gm.challenges[15].target_notes:
		fa.append(NoteData.to_midi(nota))
	var fa_ok: bool = fa.size() == 8 and fa[0] == NoteData.to_midi("Fa4") and fa[7] == NoteData.to_midi("Fa5")
	for j in range(7):
		if fa_ok and fa[j + 1] - fa[j] != patron[j]:
			fa_ok = false
	_mark("fa_mayor_ionica", fa_ok)
	_mark("fa_tiene_sib", gm.challenges[15].target_notes.has("Sib4"))

	# --- Ritmos: beats exactos de las 4 particiones (4/4, cada una suma 4.0) ---
	var ritmos := {
		"Pulso de la espiral": [0.5, 1.0, 2.0, 3.0, 3.5, 3.75],
		"Eco entrecortado": [0.0, 0.5, 1.0, 1.5, 1.75, 2.5, 3.5],
		"Brisa de los jardines": [0.0, 1.0, 1.5, 1.75, 2.0, 3.0, 3.5],
		"Silencio entre nubes": [0.0, 0.5, 2.0, 2.25, 2.5, 3.0, 3.5, 3.75],
	}
	var ritmos_vistos := 0
	for ch in gm.challenges:
		if int(ch.challenge_type) != 2 or not ritmos.has(ch.title):
			continue
		ritmos_vistos += 1
		var esperado: Array = ritmos[ch.title]
		var exacto: bool = ch.rhythm_beats.size() == esperado.size()
		if exacto:
			for i in esperado.size():
				if absf(float(ch.rhythm_beats[i]) - float(esperado[i])) > 0.001:
					exacto = false
		_mark("ritmo_" + ch.title.replace(" ", "_"), exacto)
	_mark("ritmos_4_vistos", ritmos_vistos == 4)

	# --- Ronda 43: la partitura ESCRITA respeta los 4 grupos del usuario ---
	# ♫ (par de corcheas) · (silencio de negra) ♬♪ (grupo img3) ♪♬ (grupo img2)
	var nube: SpellChallengeData = null
	for ch in gm.challenges:
		if ch.title == "Silencio entre nubes":
			nube = ch
	var nota_ok: bool = nube != null and SpellChallengeData.notation(
		nube.rhythm_beats, int(nube.beats_per_bar), 2) == "♫ · ♬ ♪ ♪ ♬ | ♫ · ♬ ♪ ♪ ♬"
	_mark("silencio_nubes_notacion", nota_ok)

	# --- Teclado: rangos y bemoles ---
	var r_la = gm.keyboard_range_for(gm.challenges[14])
	_mark("la_rango", r_la.x == NoteData.to_midi("La4") and r_la.y == 13)
	var r_fa = gm.keyboard_range_for(gm.challenges[15])
	_mark("fa_rango", r_fa.x == NoteData.to_midi("Fa4") and r_fa.y == 13)
	gm.keyboard.set_range(r_fa.x, r_fa.y, true)
	_mark("fa_tecla_Sib4", gm.keyboard._buttons.has("Sib4"))
	_mark("fa_no_La#4", not gm.keyboard._buttons.has("La#4"))
	gm.keyboard.set_range(r_la.x, r_la.y)
	_mark("la_tecla_Do#5", gm.keyboard._buttons.has("Do#5"))
	_mark("la_no_Sib", not gm.keyboard._buttons.has("Sib4"))

	# --- WAV horneados de las escalas nuevas (todos los semitonos cubiertos) ---
	for i in [14, 15]:
		var ch2 = gm.challenges[i]
		var timbre: String = "campana" if i == 14 else "arpa"
		var wavs := true
		for nota in ch2.required_note_sequence():
			var m: int = NoteData.to_midi(nota)
			var nombre: String = NoteData.from_midi(m)
			if not ResourceLoader.exists("res://assets/audio/notes/%s/%s.wav" % [timbre, nombre]):
				wavs = false
				print("   falta WAV: ", timbre, "/", nombre)
		_mark("wavs_%s" % timbre, wavs)

	# --- Carga de zonas en el mundo ---
	gm._load_zone(4)
	await get_tree().process_frame
	_mark("mundo_z5", gm._zone_index == 4)
	_mark("z5_portales", gm._portals.size() == 4)  # Ronda 58: 2 melodicos + 2 proc
	_mark("z5_spawn", gm.world.spawn_point != Vector2.INF and gm.world.spawn_point.y > 0.0)
	_mark("z5_gate", is_finite(gm.world.gate_base_y) and gm.world.gate_base_y > 0.0)
	_mark("z5_timbre_audio", gm.audio.get_timbre() == "campana")
	gm._load_zone(5)
	await get_tree().process_frame
	_mark("mundo_z6", gm._zone_index == 5)
	_mark("z6_portales", gm._portals.size() == 5)   # Ronda 58: 2 melodicos + 2 proc + galeria bonus
	_mark("z6_spawn", gm.world.spawn_point != Vector2.INF and gm.world.spawn_point.y > 0.0)
	_mark("z6_gate", is_finite(gm.world.gate_base_y) and gm.world.gate_base_y > 0.0)
	_mark("z6_timbre_audio", gm.audio.get_timbre() == "arpa")

	print("BOSQUE56 done ", _pass, " of ", _pass + _fail, " fails ", _fail)
	get_tree().quit()

func _mark(nombre: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("SMOKE FAIL: ", nombre)