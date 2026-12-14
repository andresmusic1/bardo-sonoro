extends Node
## Prueba de humo headless (Fase 4, ronda 45): notacion escrita de los ritmos
## clasicos, puerta de fallo/reintento (R20) sobre un slot procedural del
## Valle, resolucion EN TIEMPO REAL de ese slot (taps sobre su patron
## generado), victoria con meta doble (10 melodicos + 12 procedurales),
## teclado adaptable y revelado del Bosque de los Ecos (bonus del bosque 6)
## con 6 ritmos procedurales en Tempo Perfecto.

func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	var gm = scene.instantiate()   # acceso dinamico adrede
	add_child(gm)
	await get_tree().process_frame
	# Independencia del nivel.cfg del jugador: la prueba exige iniciación
	# (densidad/patrones conocidos), así no depende de lo que elija en el titulo.
	gm._nivel = "iniciacion"
	gm._solved_proc.clear()   # el nivel.cfg real del jugador no contamina la prueba
	gm._proc_best.clear()
	gm._load_zone(0)
	await get_tree().process_frame

	print("SMOKE minimap_size=", gm.minimap.size)
	print("SMOKE ambient_playing=", gm.ambient._player.playing)
	print("SMOKE meta=", gm._melodic_total, "+", gm._proc_total)

	# 0) La notacion ESCRITA de los ritmos clasicos no cambia (patrones fijos).
	var ov := SpellCastOverlay.new()
	var expected_patterns := {
		"res://resources/challenges/ritmo_marchinga.tres": "♩ ♩ ♫ ♩ | ♩ ♩ ♫ ♩",
		"res://resources/challenges/ritmo_corcheas.tres": "♩ ♫ ♫ ♩ | ♩ ♫ ♫ ♩",
		"res://resources/challenges/duelo_bardo_oscuro.tres": "♫ ♫ ♩ ♫ | ♫ ♫ ♩ ♫",
	}
	var pat_ok := 0
	for path in expected_patterns:
		var got: String = ov._pattern_text(load(path))
		if got == String(expected_patterns[path]):
			pat_ok += 1
		else:
			print("SMOKE pattern_bad=", path, " got=", got)
	print("SMOKE patterns PASS=", pat_ok, "/", expected_patterns.size())
	ov.free()

	# 1) Meta doble: 12 melodicos unicos y 11 de 12 slots procedurales; falta
	#    el slot 1_1 del Valle (Portal_3), que se resolvera a mano abajo.
	var melodic_ids := [1, 4, 5, 7, 10, 13, 16, 21, 22, 23, 24, 25]
	for mid in melodic_ids:
		gm._solved[gm.challenges[mid - 1]] = true
	for zi in 6:
		for j in 2:
			var key := "%d_%d" % [zi + 1, j + 1]
			if key != "1_1":
				gm._solved_proc[key] = true

	# 2) Puerta de fallo/reintento (R20) sobre el slot procedural del Valle:
	#    tocar solo el primer golpe = huecos -> «Reintentar» / «Salir del reto».
	var proc_portal: ChallengePortal = gm.get_node_or_null("WorldMap/Portal_3")
	var proc_ok: bool = proc_portal != null and proc_portal.proc_key == "1_1" \
			and proc_portal.challenge != null
	print("SMOKE proc_portal=", proc_ok, " clave=", proc_portal.proc_key if proc_portal else "-")
	var fail_reason: Array[String] = []
	gm.controller.challenge_failed.connect(func(r: String) -> void: fail_reason.append(r))
	gm.player.position = gm.world.portal_spawns[2]
	var w5 := 0.0
	while gm.controller.phase != 3 and w5 < 15.0:   # Phase.INPUT
		await get_tree().create_timer(0.02).timeout
		w5 += 0.02
	gm.controller.register_tap()   # solo el primer golpe del patron
	var w6 := 0.0
	while fail_reason.size() == 0 and w6 < 15.0:
		await get_tree().create_timer(0.1).timeout
		w6 += 0.1
	var fail_ok: bool = fail_reason.size() > 0 and fail_reason[0].contains("faltaron")
	var retry_panel_ok: bool = gm.overlay.visible and gm.overlay._failure_bar.visible \
			and gm.overlay._btn_left.text.contains("Reintentar")
	gm.overlay.restart_pressed.emit()    # boton «Reintentar»: demo+conteo de nuevo
	await get_tree().create_timer(0.3).timeout
	var retry_ok: bool = gm.controller.phase == 1 and fail_reason.size() == 1 \
			and not proc_portal.activated
	gm.overlay.next_pressed.emit()       # «Salir del reto» sin resolver
	await get_tree().create_timer(0.4).timeout
	var leave_ok: bool = gm._active_portal == null and not proc_portal.activated \
			and not gm.victory.visible
	print("SMOKE fail_gate=", fail_ok, " retry_panel=", retry_panel_ok,
		" retry=", retry_ok, " leave=", leave_ok, " reason=", fail_reason)

	# 3) Resolver el slot 1_1 EN TIEMPO REAL: taps sobre su patron generado
	#    (1 compás repeatido repeat_bars veces), dentro de su tolerancia.
	#    El Trigger queda latcheado tras el "Salir del reto" (el bardo sigue
	#    pisando la base); rearm() explícito permite volver a dispararlo.
	proc_portal.rearm()
	gm.player.position = gm.world.portal_spawns[2]
	var w2 := 0.0
	while gm._active_portal == null and w2 < 2.0:
		await get_tree().physics_frame
		w2 += 0.016
	var w3 := 0.0
	while gm.controller.phase != 3 and w3 < 10.0:   # Phase.INPUT (fin del conteo)
		await get_tree().create_timer(0.02).timeout
		w3 += 0.02
	print("SMOKE duck_db=%.1f" % gm.ambient._player.volume_db)
	var beats: Array = gm._active_portal.challenge.rhythm_beats
	var repeat: int = gm.controller.repeat_bars
	var targets: Array[float] = []
	for bar in repeat:
		for b in beats:
			targets.append(float(bar) * 4.0 + float(b))
	for tb in targets:
		var guard := 0.0
		while gm.clock.run_time_sec() < gm.clock.beat_to_time(tb) and guard < 10.0:
			await get_tree().create_timer(0.01).timeout
			guard += 0.01
		gm.controller.register_tap()
	var w4 := 0.0
	while gm.controller.phase != 4 and w4 < 8.0:    # Phase.DONE
		await get_tree().create_timer(0.1).timeout
		w4 += 0.1
	print("SMOKE score=%.1f/%d" % [gm.controller._score_sum, gm.controller._expected_times.size()])
	print("SMOKE proc_activated=", proc_portal.activated,
		" proc_solved=", gm._solved_proc.has("1_1"))

	# 4) Panel de precision y salida: la victoria se evalua al cerrar.
	await get_tree().create_timer(0.5).timeout
	var result_panel_ok: bool = gm._active_portal != null and gm.overlay.visible \
		and gm.overlay._failure_bar.visible \
		and gm.overlay._failure_label.text.contains("exigido")
	gm.overlay.next_pressed.emit()   # «Volver al bosque»
	await get_tree().create_timer(0.6).timeout
	print("SMOKE victory=", gm.victory.visible, " solved=", gm._solved.size(),
		"+", gm._solved_proc.size(), " total=", gm._melodic_total + gm._proc_total)

	# 5) Teclado adaptable: Do4..Re5 debe dar 15 teclas (Do#5/Re5 jugables).
	gm.keyboard.set_range(60, 15)
	var kb_ok: bool = gm.keyboard._buttons.size() == 15 \
		and gm.keyboard._buttons.has("Do#5") and gm.keyboard._buttons.has("Re5")
	print("SMOKE keyboard_ok=", kb_ok)

	# 6) Bosque de los Ecos (bonus del bosque 6): galeria oculta hasta 6
	#    ritmos procedurales en Tempo Perfecto; al registrarse, se revela.
	gm._load_zone(5)
	await get_tree().process_frame
	var gallery: ChallengePortal = null
	for p in gm._portals:
		if p.bonus_gallery:
			gallery = p
	var gallery_ok: bool = gallery != null and gallery.monochrome
	var door_locked_ok: bool = gallery != null and gallery.locked_hidden and not gallery.visible
	for k in ["1_1", "1_2", "2_1", "2_2", "3_1", "3_2"]:
		gm._proc_best[k] = 20.0
	var seis_ok: bool = gm._proc_perfectos() == 6
	gm._open_tempo_door()
	var door_open_ok: bool = gallery != null and not gallery.locked_hidden and gallery.visible
	print("SMOKE hidden_gallery=", door_locked_ok, "->", door_open_ok,
		" galeria=", gallery_ok, " seis_perfectos=", seis_ok)

	print("SMOKE PASS=", pat_ok == 3 and gm._melodic_total == 12 and gm._proc_total == 12
		and proc_ok and fail_ok and retry_panel_ok and retry_ok and leave_ok
		and gm._solved_proc.has("1_1") and result_panel_ok and gm.victory.visible
		and gm._active_portal == null and kb_ok
		and gallery_ok and door_locked_ok and seis_ok and door_open_ok)
	get_tree().quit()