extends Node
## Prueba headless: los 45 WAV horneados (15 notas x 3 timbres) deben cargarse
## desde NoteAudioPlayer y las notas fuera de rango deben caer al sintetizador.

func _ready() -> void:
	SaveSystem.enabled = false
	var audio := NoteAudioPlayer.new()
	add_child(audio)
	await get_tree().process_frame
	var ok := 0
	var total := 0
	for timbre in ["lira", "flauta", "campana", "arpa"]:
		audio.set_timbre(timbre)
		for midi in range(60, 75):
			total += 1
			var stream: AudioStream = audio._get_file_stream(midi)
			if stream is AudioStreamWAV:
				ok += 1
	audio.set_timbre("lira")
	var fuera: AudioStream = audio._get_file_stream(75)  # Mi5: no horneada

	# Control A: una progresion completa suena entera.
	audio.dbg_notes_played = 0
	audio.play_progression(["Do4", "Mi4", "Sol4", "Do5"], 0.2)
	await get_tree().create_timer(1.2).timeout
	var full_ok := audio.dbg_notes_played == 4

	# Control B (simula ESC a mitad de previsualizacion): tras stop_all()
	# ninguna nota pendiente debe sonar; solo la primera ya emitida cuenta.
	audio.dbg_notes_played = 0
	audio.play_progression(["Do4", "Mi4", "Sol4", "Do5"], 0.3)
	await get_tree().create_timer(0.35).timeout  # suena Do4 y quizas Mi4
	audio.stop_all()                              # = ESC: stop_challenge
	await get_tree().create_timer(1.5).timeout
	var played_mid := audio.dbg_notes_played
	var esc_ok := played_mid <= 2  # Do4 (+Mi4 si justo cay6 dentro); jamas 4

	print("AUDIO_PROBE wav=", ok, "/", total, " fallback_synth=", 1 if fuera == null else 0)
	print("AUDIO_PROBE progression_full=", full_ok, " tras_esc_suenan=", played_mid, " esc_ok=", esc_ok)
	print("AUDIO_PROBE PASS=", 1 if (ok == total and fuera == null and full_ok and esc_ok) else 0)
	get_tree().quit(0)
