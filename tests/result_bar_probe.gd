extends Node

## Probe (ronda 60): con el overlay DENTRO de game_main (tamano real) mide el
## panel de resultado en los tres casos: notas resueltas, ritmo resuelto y
## ritmo FALLIDO (_on_failed debe posicionar el panel, no dejarlo viejo).

func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	var ov = gm.overlay
	var w: float = ov.size.x
	# 1) Notas resueltas: centrado en X, y=400 (sobre el teclado).
	ov._challenge = load("res://resources/challenges/escala_do_mayor.tres")
	ov._show_result(true, "prueba notas")
	await get_tree().process_frame
	var pn: Rect2 = ov._failure_bar.get_global_rect()
	# 2) Ritmo resuelto: centrado, y debajo del caption de puntaje (562).
	ov._challenge = load("res://resources/challenges/ritmo_corcheas.tres")
	ov._show_result(true, "prueba ritmo")
	await get_tree().process_frame
	var pr: Rect2 = ov._failure_bar.get_global_rect()
	# 3) Ritmo fallido: _on_failed debe reposicionar el panel.
	ov._failure_bar.position = Vector2(-999, -999)
	ov._on_failed("Te faltaron 1 golpes de 10")
	await get_tree().process_frame
	var pf: Rect2 = ov._failure_bar.get_global_rect()
	var cx: float = (w - 760.0) / 2.0
	var ok: bool = abs(pn.position.x - cx) < 1.0 and pn.position.y == 400.0 \
		and abs(pr.position.x - cx) < 1.0 and pr.position.y >= 562.0 \
		and abs(pf.position.x - cx) < 1.0 and pf.position.y >= 562.0 \
		and pr.position == pf.position
	print("PROBE size=", ov.size, " notas=", pn.position, " ritmo=", pr.position, " fallo=", pf.position)
	print("RESULTPOS_SMOKE PASS=", ok)
	get_tree().quit(0)