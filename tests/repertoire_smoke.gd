extends Node
## Smoke del repertorio del bardo (fase 7B): el registro estatico coincide
## con la escena, las filas siguen el estado del guardado y "Escuchar" suena
## progresion (notas) y percusion (ritmo) sin crashear.


func _ready() -> void:
	SaveSystem.enabled = false
	var fails := 0

	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	# 1. Registro estatico == challenges de la escena (orden y tamano).
	var scene_challenges: Array = gm.get("challenges")
	var registry: Array[SpellChallengeData] = GameMain.challenge_registry()
	var same := scene_challenges.size() == registry.size()
	if same:
		for i in registry.size():
			if scene_challenges[i] != registry[i]:
				same = false
				break
	fails += 0 if same else 1
	print("REPERTOIRE registry==scene=", same, " n=", registry.size())

	# 2. Guardado simulado [1, 3]: exactamente 2 filas con boton Escuchar.
	var ov := RepertoireOverlay.new()
	add_child(ov)
	ov.build(registry, [1, 3])
	await get_tree().process_frame
	var rows: Node = ov.get_node("Caja/Scroll/Filas")
	var unlocked := 0
	for i in registry.size():
		var row: Node = rows.get_child(i)
		if row.get_node_or_null("Escuchar_%d" % (i + 1)) != null:
			unlocked += 1
	var ok_unlocked := unlocked == 2
	fails += 0 if ok_unlocked else 1
	print("REPERTOIRE unlocked=", unlocked, " (esperado 2)")

	# 3. Escuchar en una nota (id 1, escala): la primera nota suena enseguida.
	var audio: NoteAudioPlayer = ov.get_node("RepertorioAudio")
	var before_notes := audio.dbg_notes_played
	ov.get_node("Caja/Scroll/Filas/Fila_1/Escuchar_1").pressed.emit()
	await get_tree().create_timer(0.6).timeout
	var notes := audio.dbg_notes_played - before_notes
	var ok_notes := notes >= 1
	fails += 0 if ok_notes else 1

	# 4. Escuchar en un ritmo (id 3): al menos un tap sobre la rejilla.
	var before_taps := audio.dbg_taps_played
	ov.get_node("Caja/Scroll/Filas/Fila_3/Escuchar_3").pressed.emit()
	await get_tree().create_timer(0.5).timeout
	var taps := audio.dbg_taps_played - before_taps
	var ok_taps := taps >= 1
	fails += 0 if ok_taps else 1
	print("REPERTOIRE listen notes=", notes, " taps=", taps)

	# 5. Detalle con notacion y cierre por close().
	var detail_lbl: Label = ov.get_node("Caja/Detalle")
	var detail := detail_lbl.text
	var ok_detail := detail != ""
	fails += 0 if ok_detail else 1
	ov.close()
	var ok_closed := not ov.visible
	fails += 0 if ok_closed else 1
	print("REPERTOIRE detalle='", detail.left(60), "' cerrado=", ok_closed)

	print("REPERTOIRE_SMOKE PASS=", fails == 0, " fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)