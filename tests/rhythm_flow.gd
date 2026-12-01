extends Node
## Capturas del reto ritmico: (1) conteo 4-3-2-1 gigante visible,
## (2) panel "Reintentar / Salir" tras un fallo, (3) reintentar reabre el reto.


func _shot(path: String) -> void:
	# En headless no hay textura de viewport; las capturas se hacen en modo ventana.
	if DisplayServer.get_name() == "headless":
		return
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(path)

func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	var gm = scene.instantiate()   # acceso dinamico adrede
	add_child(gm)
	await get_tree().process_frame

	# Montar el reto ritmico sin portal (solo UI + controlador).
	gm.player.enabled = false
	gm.overlay.visible = true
	var portals: Array[Node] = gm.world.find_children("*", "ChallengePortal", true, false)
	gm._active_portal = portals[0] if not portals.is_empty() else null
	var ch: SpellChallengeData = load("res://resources/challenges/ritmo_corcheas.tres")
	# Comprobacion de la ilustracion de los minijuegos (imagen doble: 260x260):
	# escala -> minijuego_escala.png, ritmo -> minijuego_ritmos.png.
	var art: TextureRect = gm.overlay.get_node("MinijuegoArt")
	gm.controller.start_challenge(load("res://resources/challenges/escala_do_mayor.tres"))
	var ok_art_scale: bool = art.texture != null \
		and String(art.texture.resource_path).ends_with("minijuego_escala.png") \
		and art.custom_minimum_size == Vector2(260, 260)
	print("ART escala: ok=", ok_art_scale, " size=", art.custom_minimum_size)
	gm.controller.start_challenge(ch)
	var ok_art_ritmo: bool = art.texture != null \
		and String(art.texture.resource_path).ends_with("minijuego_ritmos.png")
	print("ART ritmo: ok=", ok_art_ritmo)

	# 1) Capturar en plena fase de conteo.
	var w := 0.0
	while gm.controller.phase != 2 and w < 15.0:   # Phase.COUNT_IN
		await get_tree().create_timer(0.02).timeout
		w += 0.02
	await get_tree().create_timer(0.4).timeout
	_shot("user://rhythm_count_shot.png")
	print("SHOT1 count_text=", gm.overlay._count_text, " phase=", gm.controller.phase)

	# 1b) Capturar en INPUT: patron escrito vs puntos con vigas de ♫.
	var w1b := 0.0
	while gm.controller.phase != 3 and w1b < 15.0:   # Phase.INPUT
		await get_tree().create_timer(0.02).timeout
		w1b += 0.02
	await get_tree().create_timer(0.15).timeout
	_shot("user://rhythm_pattern_shot.png")
	print("SHOTPATTERN written=", gm.overlay._pattern_text(ch))

	# 2) No tocar nada -> precision 0% -> fallo -> panel de decision.
	var w2 := 0.0
	while gm.controller.phase != 4 and w2 < 25.0:  # Phase.DONE
		await get_tree().create_timer(0.05).timeout
		w2 += 0.05
	await get_tree().create_timer(0.4).timeout
	print("RHYTHMFAIL overlay_visible=", gm.overlay.visible,
		" failure_bar=", gm.overlay._failure_bar.visible)
	_shot("user://rhythm_fail_shot.png")

	# 3) "Reintentar" (misma senal que el boton) reabre el reto y oculta el panel.
	gm.overlay.restart_pressed.emit()
	await get_tree().create_timer(0.5).timeout
	print("RHYTHMRETRY phase=", gm.controller.phase,
		" failure_bar=", gm.overlay._failure_bar.visible)

	# 4) ESC en pleno reto interrumpe y devuelve al bosque sin penalizar.
	var w4 := 0.0
	while gm.controller.phase != 3 and w4 < 20.0:  # Phase.INPUT
		await get_tree().create_timer(0.05).timeout
		w4 += 0.05
	var esc_ev := InputEventAction.new()
	esc_ev.action = "ui_cancel"
	esc_ev.pressed = true
	gm._unhandled_input(esc_ev)
	await get_tree().process_frame
	await get_tree().process_frame
	print("RHYTHMESC portal=", gm._active_portal, " overlay_visible=", gm.overlay.visible,
		" player_enabled=", gm.player.enabled, " phase=", gm.controller.phase)
	print("RHYTHMESC PASS=", 1 if (gm._active_portal == null and not gm.overlay.visible
		and gm.player.enabled and gm.controller.phase == 0) else 0)
	# 6) Victoria en ritmo: el juego NO debe cerrarse solo; aparece el panel
	# de precision y el jugador vuelve con "Volver al bosque".
	gm._active_portal = portals[0] if not portals.is_empty() else null
	gm.overlay.visible = true
	gm.player.enabled = false
	gm.controller.start_challenge(ch)
	var w5 := 0.0
	while gm.controller.phase != 3 and w5 < 20.0:  # Phase.INPUT
		await get_tree().create_timer(0.05).timeout
		w5 += 0.05
	for t in gm.controller._expected_times:
		var guard := 0.0
		while gm.controller.clock.run_time_sec() < t - 0.04 and guard < 12.0:
			await get_tree().create_timer(0.02).timeout
			guard += 0.02
		gm.controller.register_tap()
	var w6 := 0.0
	while gm.controller.phase != 4 and w6 < 12.0:  # Phase.DONE
		await get_tree().create_timer(0.1).timeout
		w6 += 0.1
	await get_tree().create_timer(0.4).timeout
	var lr: Dictionary = gm.controller.last_result
	_shot("user://rhythm_result_shot.png")
	var stay_ok: bool = bool(lr.get("success", false)) and gm._active_portal != null \
		and gm.overlay.visible and gm.overlay._failure_bar.visible \
		and gm.overlay._failure_label.text.contains("Precisión") \
		and gm.overlay._failure_label.text.contains("Rango")
	print("RHYTHMSOLVED pct=", lr.get("accuracy_pct"), "% perfect=", lr.get("perfect"),
		" ok=", lr.get("ok"), " misses=", lr.get("misses"), " panel=", stay_ok,
		" label=", gm.overlay._failure_label.text)
	gm.overlay.next_pressed.emit()  # boton "Volver al bosque"
	await get_tree().create_timer(0.3).timeout
	var back_ok: bool = gm._active_portal == null and not gm.overlay.visible and gm.player.enabled
	print("RHYTHMSOLVED PASS=", 1 if (stay_ok and back_ok) else 0)
	print("AUDIO notes_dropped=", gm.audio.dbg_dropped, " notes_generated=", gm.audio.dbg_generated, " rhythm_notes_played=", gm.audio.dbg_notes_played)
	get_tree().quit(0)
