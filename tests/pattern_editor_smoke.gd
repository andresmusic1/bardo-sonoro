extends Node
## Smoke del editor de patrones (fase 7B): toggles de la rejilla, notacion,
## round-trip guardar/cargar/borrar y demo de percusion.


func _ready() -> void:
	SaveSystem.enabled = false
	var fails := 0
	if FileAccess.file_exists("user://custom_patterns.cfg"):
		DirAccess.open("user://").remove("custom_patterns.cfg")

	var ed := PatternEditorOverlay.new()
	add_child(ed)
	await get_tree().process_frame

	# 1. Toggles en los pasos 0 y 4 -> beats [0.0, 1.0].
	ed.toggle_step(0)
	ed.toggle_step(4)
	var bs := ed.beats()
	var ok_beats := bs.size() == 2 and float(bs[0]) == 0.0 and float(bs[1]) == 1.0
	fails += 0 if ok_beats else 1
	print("EDITOR beats=", bs)

	# 2. Notacion viva con glifos de la rejilla (no "(silencio)").
	var nota := ed.refresh_notation()
	var ok_notation := nota.strip_edges() != "" and not "(silencio)" in nota
	fails += 0 if ok_notation else 1
	print("EDITOR nota='", nota, "'")

	# 3. Guardar -> la lista lo contiene.
	ed.get_node("Caja/FilaGuardar/Nombre").text = "Test ronda"
	var saved := ed.save_current()
	var patterns: Array = ed.saved_patterns()
	var ok_save := saved and patterns.size() == 1 and String(patterns[0]["name"]) == "Test ronda"
	fails += 0 if ok_save else 1
	print("EDITOR save=", saved, " patrones=", patterns.size())

	# 4. Estado sucio (paso 8) y Cargar recupera el guardado.
	ed.toggle_step(8)
	ed.load_pattern(0)
	var bs2 := ed.beats()
	var ok_load := bs2.size() == 2 and float(bs2[1]) == 1.0
	fails += 0 if ok_load else 1
	print("EDITOR load beats=", bs2)

	# 5. Demo: bpm 100 -> beat 0 immediato y beat 1.0 a 0.6 s = 2 taps.
	var audio: NoteAudioPlayer = ed.get_node("EditorAudio")
	var before := audio.dbg_taps_played
	ed.play_demo()
	await get_tree().create_timer(0.8).timeout
	var taps := audio.dbg_taps_played - before
	var ok_demo := taps == 2
	fails += 0 if ok_demo else 1
	print("EDITOR demo taps=", taps, " (esperado 2)")

	# 6. Borrar -> lista vacia y archivo fuera.
	ed.delete_pattern(0)
	var ok_del := ed.saved_patterns().is_empty() and not FileAccess.file_exists("user://custom_patterns.cfg")
	fails += 0 if ok_del else 1

	# 7. open/close.
	ed.open()
	var ok_open := ed.visible
	ed.close()
	var ok_close := not ed.visible
	fails += 0 if (ok_open and ok_close) else 1

	print("PATTERN_EDITOR PASS=", fails == 0, " fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)