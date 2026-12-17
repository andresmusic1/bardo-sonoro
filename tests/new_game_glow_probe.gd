extends Node
## Diagnostico Ronda 66: en una NUEVA partida (sin guardado) no debe haber
## auras. Cuenta los portales con halo visible en la zona de entrada.

func _ready() -> void:
	SaveSystem.enabled = false        # no contaminar el guardado real
	SaveSystem.pending_load = {}      # nueva partida: sin cargado pendiente
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	var glow_count := 0
	var total := 0
	for p in gm._portals:
		total += 1
		if p._glow != null and p._glow.visible:
			glow_count += 1
	print("NEWGAME_GLOW count=%d total=%d zone=%d" % [glow_count, total, gm._zone_index])
	print("  solved=%d solved_proc=%d solved_bonus=%d" % [gm._solved.size(), gm._solved_proc.size(), gm._solved_bonus.size()])
	for p in gm._portals:
		var g := "OFF"
		if p._glow != null and p._glow.visible:
			g = "ON"
		print("  portal %s key='%s' bonus=%s glow=%s" % [p.name, p.proc_key, str(p.bonus_gallery), g])
	gm.queue_free()
	get_tree().quit(0)