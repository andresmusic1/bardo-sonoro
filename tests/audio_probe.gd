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
	print("AUDIO_PROBE wav=", ok, "/", total, " fallback_synth=", 1 if fuera == null else 0)
	print("AUDIO_PROBE PASS=", 1 if (ok == total and fuera == null) else 0)
	get_tree().quit(0)
