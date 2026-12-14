extends Node
## Probe temporal: captura el HUD sobre el bosque mas brillante (jardines)
## para verificar la legibilidad del texto tras el cambio de estilo (Ronda 63).

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	gm._nivel = "iniciacion"
	gm._load_zone(5)
	await get_tree().process_frame
	await get_tree().process_frame
	gm._update_hud()
	for i in 4:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://hud_readability.png")
	print("HUD_SHOT saved ", img.get_width(), "x", img.get_height())
	get_tree().quit(0)