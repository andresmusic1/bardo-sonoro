extends Node
## Captura el render real de una zona del mapa (con ventana real, no headless)
## para analizar con PIL que se ve efectivamente dibujado sobre la carta.


func _ready() -> void:
	SaveSystem.enabled = false
	SaveSystem.selected_prota = "prota_5"
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().create_timer(2.5).timeout
	for idx in gm.get("zones").size():
		gm.call("_load_zone", idx)
		await get_tree().create_timer(2.0).timeout
		var world: WorldMap = gm.get_node("WorldMap") as WorldMap
		var img := get_viewport().get_texture().get_image()
		img.save_png("user://map_shot_%d.png" % idx)
		print("MAP_SHOT ", idx, " ", world.zone_name, " ", img.get_width(), "x", img.get_height())
	get_tree().quit(0)
