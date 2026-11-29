extends Node
## Capturas del reto ritmico: (1) conteo 4-3-2-1 gigante visible,
## (2) panel "Reintentar / Salir" tras un fallo, (3) reintentar reabre el reto.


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
	gm.controller.start_challenge(ch)

	# 1) Capturar en plena fase de conteo.
	var w := 0.0
	while gm.controller.phase != 2 and w < 15.0:   # Phase.COUNT_IN
		await get_tree().create_timer(0.02).timeout
		w += 0.02
	await get_tree().create_timer(0.4).timeout
	var shot1 := get_viewport().get_texture().get_image()
	shot1.save_png("user://rhythm_count_shot.png")
	print("SHOT1 count_text=", gm.overlay._count_text, " phase=", gm.controller.phase)

	# 1b) Capturar en INPUT: patron escrito vs puntos con vigas de ♫.
	var w1b := 0.0
	while gm.controller.phase != 3 and w1b < 15.0:   # Phase.INPUT
		await get_tree().create_timer(0.02).timeout
		w1b += 0.02
	await get_tree().create_timer(0.15).timeout
	get_viewport().get_texture().get_image().save_png("user://rhythm_pattern_shot.png")
	print("SHOTPATTERN written=", gm.overlay._pattern_text(ch))

	# 2) No tocar nada -> precision 0% -> fallo -> panel de decision.
	var w2 := 0.0
	while gm.controller.phase != 4 and w2 < 25.0:  # Phase.DONE
		await get_tree().create_timer(0.05).timeout
		w2 += 0.05
	await get_tree().create_timer(0.4).timeout
	print("RHYTHMFAIL overlay_visible=", gm.overlay.visible,
		" failure_bar=", gm.overlay._failure_bar.visible)
	var shot2 := get_viewport().get_texture().get_image()
	shot2.save_png("user://rhythm_fail_shot.png")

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
	print("AUDIO notes_dropped=", gm.audio.dbg_dropped, " notes_generated=", gm.audio.dbg_generated, " rhythm_notes_played=", gm.audio.dbg_notes_played)
	get_tree().quit(0)
