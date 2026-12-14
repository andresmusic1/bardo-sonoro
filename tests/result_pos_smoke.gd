extends Node

## Smoke (ronda 60): ubicacion del panel de resultado por tipo de minijuego.
## Notas: y=400 (sobre el teclado). Ritmo: y debajo del caption (>=562),
## sin solapar la partitura ni los botones.

func _ready() -> void:
	SaveSystem.enabled = false
	var ov := SpellCastOverlay.new()
	add_child(ov)
	await get_tree().process_frame
	ov._challenge = load("res://resources/challenges/escala_do_mayor.tres")
	ov._show_result(true, "probe")
	var pn: Vector2 = ov._failure_bar.position
	ov._challenge = load("res://resources/challenges/ritmo_corcheas.tres")
	ov._show_result(true, "probe")
	var pr: Vector2 = ov._failure_bar.position
	print("PROBE notas_y=", pn.y, " ritmo_y=", pr.y)
	print("RESULTPOS_SMOKE PASS=", pn.y == 400.0 and pr.y >= 562.0)
	get_tree().quit()