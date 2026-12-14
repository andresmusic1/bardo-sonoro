extends Node
## Smoke de integracion de mundo (ronda 45): 2 slots de ritmo procedural por
## bosque con reto generado valido, meta doble (10 melodicos + 12 procedurales),
## galeria bonus B&W oculta del bosque 6 y victoria con ambos contadores.

var _pass := 0
var _fail := 0


func _mark(nombre: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("SMOKE FAIL: ", nombre)


func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	# Independencia del nivel.cfg del jugador: la prueba exige iniciación.
	gm._nivel = "iniciacion"
	gm._solved_proc.clear()   # el nivel.cfg real del jugador no contamina la prueba
	gm._proc_best.clear()
	gm._load_zone(0)
	await get_tree().process_frame

	_mark("meta_melodica_12", gm._melodic_total == 12)
	_mark("meta_proc_12", gm._proc_total == 12)
	# El HUD describe las figuras del bosque actual (derivadas de los pesos).
	gm._update_hud()
	_mark("hud_figuras", gm.hud.text.contains("Figuras del bosque"))
	_mark("hud_figuras_negra", gm.hud.text.contains("negra"))
	# beam_groups (fuente única de vigas): triple corchea+2 semicorcheas y
	# pareja de corcheas dentro de su pulso -> viga simple; par puro de
	# semicorcheas -> doble viga.
	var gpos := PackedFloat64Array([0.0, 1.0, 1.5, 1.75, 2.0, 2.5, 2.75])
	var gdur := PackedFloat64Array([1.0, 0.5, 0.25, 0.25, 1.0, 0.5, 0.5])
	var gg: Array = SpellChallengeData.beam_groups(gpos, gdur)
	_mark("beam_triple", gg.size() == 2 and gg[0]["bi"] == 1 and gg[0]["bj"] == 4 \
			and absf(float(gg[0]["sum"]) - 1.0) < 0.01)
	_mark("beam_eight_pair", gg.size() == 2 and gg[1]["bi"] == 5 and gg[1]["bj"] == 7 \
			and absf(float(gg[1]["sum"]) - 1.0) < 0.01)
	var gp2 := PackedFloat64Array([0.0, 2.0, 2.5, 2.75])
	var gd2 := PackedFloat64Array([1.0, 1.0, 0.25, 0.25])
	var gg2: Array = SpellChallengeData.beam_groups(gp2, gd2)
	_mark("beam_six_pair", gg2.size() == 1 and gg2[0]["bi"] == 2 and gg2[0]["bj"] == 4 \
			and absf(float(gg2[0]["sum"]) - 0.5) < 0.01)

	# Cada zona: exactamente 2 portales procedurales con reto generado valido.
	for i in 6:
		gm._load_zone(i)
		await get_tree().process_frame
		var procs: Array = []
		for p in gm._portals:
			if p.proc_key != "" and p.proc_key != "bonus":
				procs.append(p)
		_mark("zona_%d_proc2" % i, procs.size() == 2)
		for j in 2:
			var key := "%d_%d" % [i + 1, j + 1]
			var found := false
			for p in procs:
				if p.proc_key == key:
					found = true
					var errs = p.challenge.validate()
					_mark("reto_%d_%d_valido" % [i + 1, j + 1], errs.size() == 0)
					_mark("reto_%d_%d_ritmo" % [i + 1, j + 1],
						p.challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM)
			_mark("clave_%s" % key, found)
		var melo := 0
		for p in gm._portals:
			if p.proc_key == "" and not p.bonus_gallery:
				melo += 1
		var esperado: int = int(gm.zones[i].challenge_ids.size()) - int(gm.zones[i].procedural_keys.size())
		if gm.zones[i].bonus_portal_cell >= 0:
			esperado -= 1   # la galeria bonus no cuenta como melodico
		_mark("zona_%d_melodicos" % i, melo == esperado)
	_mark("sin_ocultos_viejos", gm.zones[2].hidden_challenge_ids.is_empty())
	_mark("cfgs_12", gm._proc_cfgs.size() == 12)

	# Bonus del bosque 6: galeria B&W oculta tras 6 ritmos perfectos.
	gm._load_zone(5)
	await get_tree().process_frame
	var gallery: ChallengePortal = null
	for p in gm._portals:
		if p.bonus_gallery:
			gallery = p
	_mark("galeria_existe", gallery != null)
	_mark("galeria_bn", gallery != null and gallery.monochrome)
	_mark("galeria_oculta", gallery != null and gallery.locked_hidden and not gallery.visible)
	for k in ["1_1", "1_2", "2_1", "2_2", "3_1", "3_2"]:
		gm._proc_best[k] = 25.0
	_mark("seis_perfectos", gm._proc_perfectos() == 6)
	gm._open_tempo_door()
	_mark("galeria_revelada", gallery != null and not gallery.locked_hidden and gallery.visible)

	# Victoria: ambos contadores cerrados -> pantalla de victoria.
	# Ronda 57: los 12 melodicos unicos del mundo.
	for mid in [1, 4, 5, 7, 10, 13, 16, 21, 22, 23, 24, 25]:
		gm._solved[gm.challenges[mid - 1]] = true
	for zi in 6:
		for j in 2:
			gm._solved_proc["%d_%d" % [zi + 1, j + 1]] = true
	gm._close_challenge()
	_mark("victoria", gm.victory.visible)

	print("WORLDRHYTHM done ", _pass, " of ", _pass + _fail, " fails ", _fail)
	get_tree().quit()