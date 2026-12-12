extends Node
## Smoke del Modo Iniciación (fase 8): la rejilla solo lista los retos
## RHYTHM del registro, "Jugar" lanza el reto completo (demo + conteo +
## golpes), el resultado vuelve a la rejilla y ESC cierra el modo.


func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var fails := 0

	var ini := IniciacionOverlay.new()
	add_child(ini)
	await get_tree().process_frame

	# 1. La rejilla = solo retos RHYTHM del registro, en orden de ids.
	var registry := GameMain.challenge_registry()
	var rhythms: Array[SpellChallengeData] = []
	for c in registry:
		if c.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
			rhythms.append(c)
	ini.build(registry)
	var ok_cards := ini.card_count() == rhythms.size()
	fails += 0 if ok_cards else 1
	print("INICIACION cards=", ini.card_count(), " (esperado ", rhythms.size(), ")")

	# 2. Abrir y cerrar emite "closed".
	var closed := [false]
	ini.closed.connect(func() -> void: closed[0] = true)
	ini.open()
	var ok_open := ini.visible
	ini.close()
	var ok_close: bool = not ini.visible and bool(closed[0])
	fails += 0 if (ok_open and ok_close) else 1
	print("INICIACION open_close=", ok_open, "/", ok_close)

	# 3. Jugar la primera tarjeta (ritmo_corcheas) hasta el resultado.
	ini.open()
	ini._play(0)
	var ok_play := ini.in_challenge() and ini._hud.visible
	print("INICIACION play=", ok_play, " reto=", ini._current.title)

	var w := 0.0
	while ini._controller.phase != SoundMagicController.Phase.INPUT and w < 25.0:
		await get_tree().create_timer(0.05).timeout
		w += 0.05
	for t in ini._controller._expected_times:
		var guard := 0.0
		while ini._controller.clock.run_time_sec() < t - 0.04 and guard < 12.0:
			await get_tree().create_timer(0.02).timeout
			guard += 0.02
		ini._controller.register_tap()
	var w2 := 0.0
	while ini._controller.phase != SoundMagicController.Phase.DONE and w2 < 12.0:
		await get_tree().create_timer(0.1).timeout
		w2 += 0.1
	await get_tree().create_timer(0.4).timeout
	var lr: Dictionary = ini._controller.last_result
	var ok_result := bool(lr.get("success", false)) and ini._hud._failure_bar.visible
	var ok_labels := ini._hud._btn_right.text == "Volver a la rejilla"
	fails += 0 if (ok_result and ok_labels) else 1
	print("INICIACION result success=", lr.get("success"), " pct=", lr.get("accuracy_pct"),
		" panel=", ok_result, " labels=", ok_labels)

	# 4. "Volver a la rejilla" -> rejilla de nuevo, HUD oculto.
	ini._hud.next_pressed.emit()
	await get_tree().process_frame
	var ok_back := not ini.in_challenge() and not ini._hud.visible and ini.visible
	fails += 0 if ok_back else 1
	print("INICIACION back_to_grid=", ok_back)

	# 5. ESC en pleno reto: interrumpe y devuelve a la rejilla sin penalizar.
	ini._play(0)
	var w3 := 0.0
	while ini._controller.phase != SoundMagicController.Phase.INPUT and w3 < 25.0:
		await get_tree().create_timer(0.05).timeout
		w3 += 0.05
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	ini._unhandled_input(esc)
	await get_tree().process_frame
	await get_tree().process_frame
	var ok_esc := not ini.in_challenge() and not ini._hud.visible
	fails += 0 if ok_esc else 1
	print("INICIACION esc_exit=", ok_esc, " phase=", ini._controller.phase)

	# 6. ESC en la rejilla: cierra el modo.
	var esc2 := InputEventAction.new()
	esc2.action = "ui_cancel"
	esc2.pressed = true
	ini._unhandled_input(esc2)
	await get_tree().process_frame
	var ok_esc_close := not ini.visible
	fails += 0 if ok_esc_close else 1
	print("INICIACION esc_close=", ok_esc_close)

	print("INICIACION PASS=", fails == 0, " fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)