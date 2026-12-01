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

	gm.controller.register_note("Do4")
	gm.controller.register_note("Sol4")
	await get_tree().create_timer(0.5).timeout
	print("SMOKE solved_portal_activated=", portal.activated)
	print("SMOKE player_frozen=", not gm.player.enabled)

	# El reto NO se cierra solo: se sale con el boton "Volver al bosque".
	gm.overlay.next_pressed.emit()
	await get_tree().create_timer(0.6).timeout
	print("SMOKE closed_ok=", gm._active_portal == null and gm.player.enabled)
	print("SMOKE PASS=", portal.activated and gm._active_portal == null and gm.player.enabled and portal_art.texture != null and String(portal_art.texture.resource_path).ends_with("minijuego_escala.png"))
	get_tree().quit()
