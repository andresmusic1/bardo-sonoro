extends Node
## Ronda 67: el nombre del jugador sobrevive el guardado (partida.cfg) y el
## arranque limpio ignora el progreso viejo. Escribe el guardado real y lo
## borra al final para no dejar residuos (el jugador no tenia partida.cfg).

func _ready() -> void:
	var fails := 0
	# 1) nombre + zona ida y vuelta por el guardado real
	SaveSystem.player_name = "Ana"
	var ok := SaveSystem.save_game(2, [1, 2, 3], "", true, "bardo", true)
	if not ok:
		fails += 1
		print("NAME round-trip FAIL: save_game devolvio false")
	var d := SaveSystem.load_game()
	if String(d.get("nombre", "")) != "Ana":
		fails += 1
		print("NAME round-trip FAIL: nombre='%s'" % String(d.get("nombre", "")))
	if int(d.get("zona", -1)) != 2:
		fails += 1
		print("NAME round-trip FAIL: zona=%d" % int(d.get("zona", -1)))
	# 2) limpieza: borrar el guardado y confirmar que load_game queda vacio
	SaveSystem.delete_save()
	if SaveSystem.has_save():
		fails += 1
		print("NAME cleanup FAIL: queda guardado en disco")
	if not SaveSystem.load_game().is_empty():
		fails += 1
		print("NAME cleanup FAIL: load_game no vacio")
	print("NAME_PROBE " + ("PASS" if fails == 0 else "FAIL(%d)" % fails))
	get_tree().quit(0 if fails == 0 else 1)