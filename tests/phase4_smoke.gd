extends Node
## Prueba de humo headless (Fase 4): minimapa + ambiente + zona del jefe +
## victoria. Marca los 7 hechizos comunes como ya dominados, viaja al Bosque
## Susurrante, abre el portal morado del Bardo Oscuro, comprueba que el
## ambiente se agacha, toca el patron ritmico (2 compases) y espera la
## pantalla de victoria.

## Punto donde hay que aparcar al bardo para que sus PIES pisen el umbral de
## la puerta de viaje (ronda 35): antes se aparca en el centro de la celda "X".
func _gate_stand(gm) -> Vector2:
	return Threshold.stand_at(gm.player, gm.world.gate_base_y, gm.world.gate_center_x)


func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	var gm = scene.instantiate()   # acceso dinamico adrede
	add_child(gm)
	await get_tree().process_frame

	print("SMOKE minimap_size=", gm.minimap.size)
	print("SMOKE ambient_playing=", gm.ambient._player.playing)

	# 0) El patron ESCRITO debe coincidir con el esquema de puntos:
	# pares de corcheas agrupados como ♫, silencios como ·.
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

	# 1) Dominar ya los retos comunes (solo falta el duelo del jefe; los
	# retos de puerta oculta tampoco deben contarse entre los dominados).
	# Se marcan por recurso, saltando los que tienen boss=true y los ids
	# ocultos de cada zona, sin depender de la posicion en el registry.
	var hidden: Array = []
	for z: ZoneData in gm.zones:
		for hid: int in z.hidden_challenge_ids:
			hidden.append(gm.challenges[hid - 1])
	for i in gm.challenges.size():
		var ch: SpellChallengeData = gm.challenges[i]
		if ch.boss or hidden.has(ch):
			continue
		gm._solved[ch] = true

	var marchinga: SpellChallengeData = gm.challenges[5]
	print("SMOKE marchinga_title=", marchinga.title)
	gm._solved.erase(marchinga)   # solo la Marcha: 2c la resolvera a mano
	# 2) Viajar valle -> ruinas -> bosque.
	for expected in ["Ruinas del Sol", "Bosque Susurrante"]:
		gm.player.position = _gate_stand(gm)
		var w := 0.0
		while gm.world.zone_name != expected and w < 6.0:
			await get_tree().physics_frame
			await get_tree().create_timer(0.05).timeout
			w += 0.05
		await get_tree().create_timer(1.2).timeout   # terminar fundido
	print("SMOKE zone_now=", gm.world.zone_name)
	var boss_portal = gm.get_node_or_null("WorldMap/Portal_1")
	print("SMOKE boss_portal=", boss_portal != null and boss_portal.challenge.boss)

	# 3) Abrir el duelo y comprobar el "duck" del ambiente.
	gm.controller.challenge_failed.connect(func(reason: String) -> void: print("SMOKE failed=", reason))
	gm.controller.input_evaluated.connect(func(msg: String, _ok: bool) -> void: print("SMOKE fb=", msg))
	var demo_slots: Array[int] = []
	var demo_times: Array[int] = []
	gm.controller.pattern_demo.connect(func(s: int) -> void:
		demo_slots.append(s)
		demo_times.append(Time.get_ticks_usec()))
	var tap_results: Array[String] = []
	var count_times: Array[int] = []
	gm.clock.beat_tick.connect(func(_b: int, is_ci: bool) -> void:
		if is_ci and demo_times.size() == 7:
			count_times.append(Time.get_ticks_usec()))
	gm.controller.tap_judged.connect(func(_s: int, r: String, _ms: float) -> void: tap_results.append(r))

	# 2c) Regla R20: si faltan golpes, el reto NO pasa (quedo sin resolver),
	# el panel ofrece «Reintentar» (rehace demo+conteo desde cero) y «Salir
	# del reto». Tocar solo el primer golpe y dejar el resto = huecos.
	var ritmo_portal: ChallengePortal = null
	for p in gm._portals:
		if p.challenge != null and p.challenge.challenge_type == 2 \
				and not p.challenge.boss and not p.master_door:
			ritmo_portal = p
	var fail_reason: Array[String] = []
	gm.controller.challenge_failed.connect(func(r: String) -> void: fail_reason.append(r))
	gm.player.position = ritmo_portal.global_position
	var w5 := 0.0
	while gm.controller.phase != 3 and w5 < 15.0:   # Phase.INPUT
		await get_tree().create_timer(0.02).timeout
		w5 += 0.02
	var w7 := 0.0
	while gm.clock.run_time_sec() < 0.0 and w7 < 5.0:
		await get_tree().create_timer(0.02).timeout
		w7 += 0.02
	gm.controller.register_tap()   # solo el primer golpe de la marcha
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
			and not ritmo_portal.activated
	gm.overlay.next_pressed.emit()       # «Salir del reto» sin resolver
	await get_tree().create_timer(0.4).timeout
	var leave_ok: bool = gm._active_portal == null and not ritmo_portal.activated
	gm._solved[ritmo_portal.challenge] = true   # restaurar: victoria exige todos
	print("SMOKE fail_gate=", fail_ok, " retry_panel=", retry_panel_ok,
		" retry=", retry_ok, " leave=", leave_ok, " reason=", fail_reason,
		" restored=", gm._solved.has(ritmo_portal.challenge))
	demo_slots.clear()
	demo_times.clear()
	count_times.clear()
	tap_results.clear()

	gm.player.position = gm.world.portal_spawns[0]
	var w2 := 0.0
	while gm._active_portal == null and w2 < 2.0:
		await get_tree().physics_frame
		w2 += 0.016
	var w3 := 0.0
	while gm.controller.phase != 3 and w3 < 10.0:   # Phase.INPUT (fin del conteo)
		await get_tree().create_timer(0.02).timeout
		w3 += 0.02
	print("SMOKE duck_db=%.1f" % gm.ambient._player.volume_db)
	print("SMOKE input_at=%.2fs waited=%.2f phase=%d" % [gm.clock.run_time_sec(), w3, gm.controller.phase])

	# 3b) Entrada anticipada: el phase INPUT debe abrir en el ULTIMO pulso del
	# conteo (run_time aun negativo), y un tap ahi se registra como golpe
	# libre sin puntuar. Y el primer click del conteo debe caer a un pulso
	# exacto del ultimo tap del ejemplo (sincronia con la rejilla del demo).
	var antipan_ok: bool = gm.controller.phase == 3 and gm.clock.run_time_sec() < 0.0
	gm.controller.register_tap()
	var early_free_ok: bool = gm.controller._score_sum == 0.0 and tap_results.size() == 0
	var sync_beat: float = gm.clock.beat_to_time(0.5) * 1000.0
	var sync_ms := float(count_times[0] - demo_times[demo_times.size() - 1]) / 1000.0
	var sync_ok := absf(sync_ms - sync_beat) < 150.0
	print("SMOKE antipan=", antipan_ok, " early_free=", early_free_ok,
		" sync_ms=%.0f beat_ms=%.0f sync_ok=%s" % [sync_ms, sync_beat, sync_ok])

	# 4) Tocar el patron del jefe EN TIEMPO REAL (corcheas sincopadas, 2 compases).
	var targets: Array[float] = []
	for bar in 2:
		for e in [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 3.5]:
			targets.append(bar * 4.0 + e)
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
	print("SMOKE boss_activated=", boss_portal.activated)
	print("SMOKE demo_ok=", demo_slots.size() == 7, " judged_ok=", tap_results.size() == 14)

	# 5) Teclado adaptable: Do4..Re5 debe dar 15 teclas (Do#5/Re5 jugables).
	gm.keyboard.set_range(60, 15)
	var kb_ok: bool = gm.keyboard._buttons.size() == 15 \
		and gm.keyboard._buttons.has("Do#5") and gm.keyboard._buttons.has("Re5")
	print("SMOKE keyboard_ok=", kb_ok)

	# 6) Victoria: el juego NO cierra solo; queda el panel de precision y se
	# sale con el boton "Volver al bosque", que dispara la pantalla de victoria.
	await get_tree().create_timer(0.5).timeout
	var result_panel_ok: bool = gm._active_portal != null and gm.overlay.visible \
		and gm.overlay._failure_bar.visible \
		and gm.overlay._failure_label.text.contains("exigido ±100 ms") \
		and gm.overlay._failure_label.text.contains("Rango")
	print("SMOKE result_panel=***", result_panel_ok, " label=", gm.overlay._failure_label.text)
	gm.overlay.next_pressed.emit()  # boton "Volver al bosque"
	await get_tree().create_timer(0.6).timeout
	print("SMOKE victory=", gm.victory.visible, " solved=", gm._solved.size(),
		" total=", gm._total_portals)
	# 7) Puerta Oculta del Tempo: bloqueada en el bosque mientras el duelo no
	# sea ±50 ms; al registrar marcas perfectas en los 3 ritmos, se revela.
	var door: ChallengePortal = null
	for p in gm._portals:
		if p.master_door:
			door = p
	var door_locked_ok: bool = door != null and door.locked_hidden and not door.visible
	var best_duelo_ok: bool = gm._rhythm_best.has(8)  # el duelo acabo de grabarse
	gm._rhythm_best[3] = {"max_abs_ms": 12.0, "pct": 100, "rank": "Tempo Perfecto ✦"}
	gm._rhythm_best[6] = {"max_abs_ms": 15.0, "pct": 100, "rank": "Tempo Perfecto ✦"}
	gm._open_tempo_door()
	var door_open_ok: bool = door != null and not door.locked_hidden and door.visible
	print("SMOKE hidden_door=", door_locked_ok, "->", door_open_ok, " best_duelo=", best_duelo_ok)
	print("SMOKE PASS=", gm.world.zone_name == "Bosque Susurrante"
		and boss_portal.activated and gm.victory.visible
		and result_panel_ok and gm._active_portal == null
		and door_locked_ok and door_open_ok and best_duelo_ok
		and antipan_ok and early_free_ok and sync_ok
		and fail_ok and retry_panel_ok and retry_ok and leave_ok
		and demo_slots.size() == 7 and tap_results.size() == 14 and kb_ok)
	get_tree().quit()
