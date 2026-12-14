extends Node
## Prueba de humo headless (temporal): mapa + portal + reto de intervalo.
## Mueve al bardo al Portal_2, espera la previsualizacion, toca Do4->Sol4
## y comprueba que el reto se resuelve y el portal se despierta.

func _ready() -> void:
	SaveSystem.enabled = false  # tests no deben escribir partida.cfg real
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	var gm = scene.instantiate()   # variable SIN tipo => acceso dinamico
	add_child(gm)
	await get_tree().process_frame

	# Camara fija por zona: zoom de ajuste y anclada al centro de la zona,
	# con la ilustracion centrada sobre la zona (nada "flota" al caminar).
	var ws: Vector2 = gm.world.world_size
	var cam_z: float = gm.camera.zoom.x
	var cam_fixed := is_equal_approx(gm.camera.position.x, ws.x * 0.5) \
		and is_equal_approx(gm.camera.position.y, ws.y * 0.5) \
		and is_equal_approx(cam_z, maxf(1.0, maxf(ws.x / 1280.0, ws.y / 720.0)))
	var bg: Node2D = gm.world.get_node("Fondo")
	var bg_center: Vector2 = bg.position + Vector2(bg.texture.get_width(), bg.texture.get_height()) \
		* bg.scale.x * 0.5
	var bg_ok := is_equal_approx(bg_center.x, ws.x * 0.5) and is_equal_approx(bg_center.y, ws.y * 0.5)
	print("SMOKE cam_fixed=", cam_fixed, " zoom=%.2f" % cam_z)
	print("SMOKE bg_centered=", bg_ok)

	var portal = gm.get_node("WorldMap/Portal_2")
	print("SMOKE portal exists=", portal != null)
	var portal_art = portal.get_node("PortalArt")
	print("SMOKE portal_art_escala=", portal_art.texture != null and String(portal_art.texture.resource_path).ends_with("minijuego_escala.png"))
	gm.player.position = gm.world.portal_spawns[1]
	var opened_wait := 0.0
	while gm._active_portal == null and opened_wait < 2.0:
		await get_tree().physics_frame
		opened_wait += 0.016
	print("SMOKE opened=", gm._active_portal != null)

	# Esperar fase INPUT (previsualizacion del intervalo).
	var waited := 0.0
	while gm.controller.phase != 3 and waited < 10.0:  # Phase.INPUT = 3
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	print("SMOKE phase=", gm.controller.phase, " waited=%.1f" % waited)

	# Ronda 57: Portal_2 del Valle es ahora la Escala de Do mayor (8 notas).
	for n in ["Do4", "Re4", "Mi4", "Fa4", "Sol4", "La4", "Si4", "Do5"]:
		gm.controller.register_note(n)
	await get_tree().create_timer(0.5).timeout
	print("SMOKE solved_portal_activated=", portal.activated)
	print("SMOKE player_frozen=", not gm.player.enabled)

	# El reto NO se cierra solo: se sale con el boton "Volver al bosque".
	gm.overlay.next_pressed.emit()
	await get_tree().create_timer(0.6).timeout
	print("SMOKE closed_ok=", gm._active_portal == null and gm.player.enabled)
	print("SMOKE PASS=", portal.activated and gm._active_portal == null and gm.player.enabled and cam_fixed and bg_ok and portal_art.texture != null and String(portal_art.texture.resource_path).ends_with("minijuego_escala.png"))
	get_tree().quit()
