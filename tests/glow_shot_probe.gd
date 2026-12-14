extends Node
## Probe temporal: enciende el neon dorado de un portal y captura el viewport
## para verificar que el contorno sigue la silueta (Ronda 64).

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	gm._nivel = "iniciacion"
	gm._load_zone(5)
	await get_tree().process_frame
	await get_tree().process_frame
	# Enciende el neon de los dos portales ritmos (izq) y uno de notas (der).
	for p in gm._portals:
		if p is ChallengePortal:
			p.set_completed(true)
	await get_tree().create_timer(0.6).timeout  # deja el pulso a mitad de brillo
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://glow_shot.png")
	print("GLOW_SHOT saved ", img.get_width(), "x", img.get_height())
	get_tree().quit(0)