extends Node

## Probe (ronda 59-bis): el panel de resultado debe quedar CENTRADO en X
## (bar 760 de ancho dentro del overlay) e Y segun tipo (ritmo 585 / notas 400).

func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	var ov = gm.overlay
	var w: float = ov.size.x
	ov._challenge = load("res://resources/challenges/escala_do_mayor.tres")
	ov._show_result(true, "12 aciertos perfectos - 0 fallos - prueba de medicion")
	await get_tree().process_frame
	var bar_n: Rect2 = ov._failure_bar.get_global_rect()
	ov._challenge = load("res://resources/challenges/ritmo_corcheas.tres")
	ov._show_result(true, "prueba")
	await get_tree().process_frame
	var bar_r: Rect2 = ov._failure_bar.get_global_rect()
	var cx: float = (w - 760.0) / 2.0
	var ok: bool = abs(bar_n.position.x - cx) < 1.0 and abs(bar_r.position.x - cx) < 1.0 \
		and bar_n.position.y == 400.0 and bar_r.position.y == 585.0 \
		and bar_n.position.x >= 0.0
	print("PROBE overlay_w=", w, " notas_x=", bar_n.position.x, " ritmo_x=", bar_r.position.x, " esperado_x=", cx)
	print("RESULTPOS_SMOKE PASS=", ok)
	get_tree().quit(0)