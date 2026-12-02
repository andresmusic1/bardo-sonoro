extends Node
## Prueba de humo headless (temporal): viaje entre zonas por la puerta dorada.
## Toca el portal 1 del valle, lo resuelve, camina a la puerta X y comprueba
## que aterriza en "Ruinas del Sol" con sus 4 portales. Luego sigue el ciclo
## (Ruinas -> Bosque -> Valle) y verifica que el reto resuelto sigue despierto.

func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	var gm = scene.instantiate()   # acceso dinamico adrede
	add_child(gm)
	await get_tree().process_frame

	# 1) Despertar el portal 1 (escala de Do) y resolverlo.
	gm.player.position = gm.world.portal_spawns[0]
	var w := 0.0
	while gm._active_portal == null and w < 2.0:
		await get_tree().physics_frame
		w += 0.016
	print("SMOKE portal1_opened=", gm._active_portal != null)
	w = 0.0
	while gm.controller.phase != 3 and w < 10.0:  # Phase.INPUT = 3
		await get_tree().create_timer(0.1).timeout
		w += 0.1
	for n in ["Do4", "Re4", "Mi4", "Fa4", "Sol4", "La4", "Si4", "Do5"]:
		gm.controller.register_note(n)
		await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(2.0).timeout   # cierre tras resolver
	gm.overlay.next_pressed.emit()   # cerrar el reto: el bardo vuelve al bosque
	await get_tree().physics_frame

	# 2) Viajar por la puerta dorada.
	gm.player.position = gm.world.gate_position
	w = 0.0
	while gm.world.zone_name == "Valle Adormecido" and w < 6.0:
		await get_tree().physics_frame
		await get_tree().create_timer(0.05).timeout
		w += 0.05
	await get_tree().create_timer(1.2).timeout   # terminar el fundido
	print("SMOKE zone_now=", gm.world.zone_name)
	print("SMOKE portals_in_ruins=", gm.get_node_or_null("WorldMap/Portal_4") != null)

	# 3) Seguir el ciclo Ruinas -> Bosque -> Valle: el reto 1 sigue resuelto.
	var guard := 0.0
	while gm.world.zone_name != "Valle Adormecido" and guard < 20.0:
		var prev: String = gm.world.zone_name
		gm.player.position = gm.world.gate_position
		while gm.world.zone_name == prev and guard < 20.0:
			await get_tree().create_timer(0.1).timeout
			guard += 0.1
		await get_tree().create_timer(1.2).timeout   # terminar el fundido
	var p1 = gm.get_node_or_null("WorldMap/Portal_1")
	print("SMOKE zone_back=", gm.world.zone_name)
	print("SMOKE portals_in_valle=", gm.get_node_or_null("WorldMap/Portal_2") != null)
	var pass_base: bool = gm.world.zone_name == "Valle Adormecido" and p1 != null and p1.activated

	# R21: la puerta de salida de Ruinas del Sol debe caer sobre la puerta
	# arqueada grande de la imagen de fondo (bosque_3.png, centro ~ (810,210) px).
	var prev3: String = gm.world.zone_name
	gm.player.position = gm.world.gate_position
	var g3 := 0.0
	while gm.world.zone_name == prev3 and g3 < 20.0:
		await get_tree().create_timer(0.1).timeout
		g3 += 0.1
	await get_tree().create_timer(1.2).timeout
	var fondo = gm.world.get_node("Fondo")
	var tex = fondo.get_texture()
	var vsize2: Vector2 = Vector2(1280.0, 720.0)
	var ws2: Vector2 = gm.world.world_size
	var z2: float = maxf(1.0, maxf(ws2.x / vsize2.x, ws2.y / vsize2.y))
	var s2: float = maxf(vsize2.x * z2 / float(tex.get_width()),
		vsize2.y * z2 / float(tex.get_height()))
	var px: Vector2 = (gm.world.gate_position - fondo.position) / s2
	var door_ok: bool = gm.world.zone_name == "Ruinas del Sol" and px.x > 755.0 and px.x < 865.0 and px.y > 135.0 and px.y < 285.0
	print("SMOKE gate_on_door=", door_ok, " zone=", gm.world.zone_name, " px=", px)
	print("SMOKE PASS=", pass_base and door_ok)
	get_tree().quit()
