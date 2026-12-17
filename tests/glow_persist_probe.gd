extends Node
## Ronda 66: el halo de portal completado debe persistir al recargar la zona
## (viajar y volver). set_completed corre despues de add_child para que el
## _glow (creado en _ready) ya exista; antes quedaba apagado al recargar.

func _ready() -> void:
	SaveSystem.enabled = false   # no contaminar el guardado real del jugador
	var fails := 0
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	var zone = gm.zones[gm._zone_index]
	var target = null
	for i in zone.challenge_ids.size():
		if zone.procedural_keys.has(i):
			continue
		var cid: int = zone.challenge_ids[i]
		if cid >= 1 and cid <= gm.challenges.size():
			target = gm.challenges[cid - 1]
			break
	if target == null:
		print("GLOW_PERSIST FAIL: sin portal melodico en la zona %d" % gm._zone_index)
		get_tree().quit(1)
		return
	gm._solved[target] = true
	gm._load_zone(gm._zone_index)   # reconstruye la zona: el portal resuelto debe encender halo
	var glow_on := false
	for p in gm._portals:
		if p.proc_key == "" and not p.bonus_gallery and p.challenge == target:
			if p._glow != null and p._glow.visible:
				glow_on = true
	if glow_on:
		print("GLOW_PERSIST PASS")
	else:
		fails += 1
		print("GLOW_PERSIST FAIL: halo apagado al recargar zona resuelta")
	gm.queue_free()
	get_tree().quit(0 if fails == 0 else 1)