extends Node

## Smoke (ronda 59): el panel de resultado se posiciona segun el tipo de reto.
## ritmo -> y=585 (abajo); notas (escala/intervalo) -> y=400 (el teclado no lo tapa).

func _ready() -> void:
	SaveSystem.enabled = false
	var ov := SpellCastOverlay.new()
	add_child(ov)
	await get_tree().process_frame
	var ry: float = -1.0
	var ny: float = -1.0
	ov._challenge = load("res://resources/challenges/ritmo_corcheas.tres")
	ov._show_result(true, "probe")
	ry = ov._failure_bar.position.y
	ov._challenge = load("res://resources/challenges/escala_do_mayor.tres")
	ov._show_result(true, "probe")
	ny = ov._failure_bar.position.y
	print("PROBE ritmo_y=", ry, " notas_y=", ny)
	print("RESULTPOS_SMOKE PASS=", ry == 585.0 and ny == 400.0)
	get_tree().quit()