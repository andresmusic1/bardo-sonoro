extends Node
## Probe: el duelo arranca al pisar su portal? (sin secciones demo previas).

var gm: Node


func _ready() -> void:
	SaveSystem.enabled = false
	var scene: PackedScene = load("res://scenes/main/game_main.tscn")
	gm = scene.instantiate()
	add_child(gm)
	await get_tree().physics_frame
	await get_tree().physics_frame
	gm.player.position = gm.world.portal_spawns.get(0, Vector2.ZERO)
	var w := 0.0
	while gm._active_portal == null and w < 4.0:
		await get_tree().physics_frame
		w += 0.016
	print("PROBE active=", gm._active_portal)
	print("PROBE traveling=", gm._traveling, " enabled=", gm.player.enabled, " paused=", get_tree().paused)
	print("PROBE shapes=", gm._portals[0].get_child_count())
	for ch in gm._portals[0].get_children():
		if ch is CollisionShape2D:
			print("PROBE shape disabled=", ch.disabled, " shape=", ch.shape)
	get_tree().quit(0)
