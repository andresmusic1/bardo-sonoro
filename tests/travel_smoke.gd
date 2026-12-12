extends Node
## Prueba de humo headless (temporal): viaje entre zonas por la puerta dorada.
## Toca el portal 1 del valle, lo resuelve, camina a la puerta X y comprueba
## que aterriza en "Ruinas del Sol" con sus 4 portales. Luego sigue el ciclo
## (Ruinas -> Bosque -> Valle) y verifica que el reto resuelto sigue despierto.

## Punto donde hay que aparcar al bardo para que sus PIES pisen el umbral de
## la puerta de viaje (ronda 35): antes se aparca en el centro de la celda "X".
func _gate_stand(gm) -> Vector2:
	return Threshold.stand_at(gm.player, gm.world.gate_base_y, gm.world.gate_center_x)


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

	# 2) Viajar por la puerta dorada. (El nombre de zona cambia segun el nivel
	# elegido; la identidad se comprueba por indice: 0=Valle, 1=Ruinas.)
	gm.player.position = _gate_stand(gm)
	w = 0.0
	while gm._zone_index == 0 and w < 6.0:
		await get_tree().physics_frame
		await get_tree().create_timer(0.05).timeout
		w += 0.05
	await get_tree().create_timer(1.2).timeout   # terminar el fundido
	print("SMOKE zone_now=", gm.world.zone_name)
	print("SMOKE portals_in_ruins=", gm.get_node_or_null("WorldMap/Portal_4") != null)

	# 3) Seguir el ciclo Ruinas -> Bosque -> Valle: el reto 1 sigue resuelto.
	var guard := 0.0
	while gm._zone_index != 0 and guard < 20.0:
		var prev: int = gm._zone_index
		gm.player.position = _gate_stand(gm)
		while gm._zone_index == prev and guard < 20.0:
			await get_tree().create_timer(0.1).timeout
			guard += 0.1
		await get_tree().create_timer(1.2).timeout   # terminar el fundido
	var p1 = gm.get_node_or_null("WorldMap/Portal_1")
	print("SMOKE zone_back=", gm.world.zone_name)
	print("SMOKE portals_in_valle=", gm.get_node_or_null("WorldMap/Portal_2") != null)
	var pass_base: bool = gm._zone_index == 0 and p1 != null and p1.activated

	# R26: la puerta de viaje de Ruinas del Sol debe calzar sobre la puerta
	# DIBUJADA en la carta de fondo (bosque_3.png, 1536x1024). Medidas con
	# perfiles de luminancia por columna y por fila: pilastra dorada izquierda
	# x834, borde de hoja izquierda x880, junta central de las dos hojas x920
	# (pico), borde de hoja derecha x956, pilastra derecha x960-970; ápex de la
	# abertura y180 y dintel luminoso y270-287 (caida brusca en y290). O sea la
	# silueta de la puerta del fondo es Rect2(878,180,80,107).
	# Se comprueban tres cosas separadas: la celda "X" (lo que se pisa) en el
	# dintel, el centro del dibujo en la silueta y el CUERPO visible de
	# puerta.png (x247-1007, y37-1248 del lienzo 1254) contenido en la silueta
	# con <= 8 px de holgura por lado.
	var prev3: String = gm.world.zone_name
	gm.player.position = _gate_stand(gm)
	var g3 := 0.0
	while gm.world.zone_name == prev3 and g3 < 20.0:
		await get_tree().create_timer(0.1).timeout
		g3 += 0.1
	await get_tree().create_timer(1.2).timeout
	var fondo = gm.world.get_node("Fondo")
	var tex = fondo.get_texture()
	# El factor de la carta se lee del nodo Fondo (no se recalcula aqui).
	var s2: float = fondo.scale.x
	var gate_px: Vector2 = (gm.world.gate_position - fondo.position) / s2
	var art: Node = gm.world.get_node("Gate/PuertaArt")
	var art_px: Vector2 = (art.global_position - fondo.position) / s2
	var open := Rect2(878, 180, 80, 107)      # silueta de la puerta dibujada
	var landing := Rect2(870, 265, 90, 40)    # dintel luminoso / umbral
	var mid: float = 1254.0 * 0.5
	var b0: Vector2 = art.global_position + (Vector2(247.0, 37.0) - Vector2(mid, mid)) * art.scale.x
	var b1: Vector2 = art.global_position + (Vector2(1007.0, 1248.0) - Vector2(mid, mid)) * art.scale.x
	var body := Rect2((b0 - fondo.position) / s2, (b1 - b0) / s2)
	var dx: float = body.get_center().x - open.get_center().x
	var dy: float = body.end.y - open.end.y
	var art_ok: bool = open.has_point(art_px)
	var landing_ok: bool = landing.has_point(gate_px)
	var body_ok: bool = bool(absf(dx) <= 8.0 and absf(dy) <= 12.0
		and body.position.x >= open.position.x - 8.0
		and body.end.x <= open.end.x + 8.0
		and body.position.y >= open.position.y - 14.0)
	var door_ok: bool = gm._zone_index == 1 and art_ok and landing_ok and body_ok
	print("SMOKE gate_on_door=", door_ok, " zone=", gm.world.zone_name,
		" celda px=", gate_px, " dibujo px=", art_px,
		" cuerpo px=", body, " silueta=", open,
		" dx=%.1f dy_base=%.1f" % [dx, dy])
	print("SMOKE PASS=", pass_base and door_ok)
	get_tree().quit()
