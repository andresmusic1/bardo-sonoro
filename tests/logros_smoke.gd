extends Node

## Smoke de los logros «Ecos del Ritmo»: evaluacion de apertura, hitos,
## bosque-ritmo, Tempo Perfecto, bosque completo y maestra; listado del panel
## (23 logros) y nombres. Logica pura de la clase Logros.

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var seis := [2, 2, 2, 2, 2, 2]   # 2 slots procedurales por bosque

	# --- Apertura y hitos por cantidad ---
	_mark("solves0_nada", Logros.evaluar(0, {}, seis).is_empty())
	_mark("solves1_chispa", Logros.evaluar(1, {}, seis).has(Logros.APERTURA_ID) and Logros.evaluar(1, {}, seis).size() == 1)
	_mark("solves5_hito1", _has(Logros.evaluar(5, {}, seis), ["chispa", "hito_1"]) and not _has(Logros.evaluar(5, {}, seis), ["hito_2"]))
	_mark("solves100_hito5", _has(Logros.evaluar(100, {}, seis), ["hito_5"]))

	# --- Bosque-ritmo ---
	_mark("bosque_parcial_no", not _has(Logros.evaluar(1, {"1_1": true}, seis), ["bosque_1"]))
	_mark("bosque_completo", _has(Logros.evaluar(2, {"1_1": true, "1_2": true}, seis), ["bosque_1"]) and not _has(Logros.evaluar(2, {"1_1": true, "1_2": true}, seis), ["bosque_2"]))

	# --- Tempo Perfecto ---
	_mark("perfecto3_p1", _has(Logros.evaluar(0, {}, seis, 3), ["perfecto_1"]) and not _has(Logros.evaluar(0, {}, seis, 3), ["perfecto_2"]))
	_mark("perfecto12_p4", _has(Logros.evaluar(0, {}, seis, 12), ["perfecto_4"]))

	# --- Bosque completo ---
	var comp1 := [true, false, false, false, false, false]
	_mark("completo1", _has(Logros.evaluar(0, {}, seis, 0, comp1), ["completo_1"]) and not _has(Logros.evaluar(0, {}, seis, 0, comp1), ["completo_2"]))

	# --- Maestra ---
	var todos := {"1_1": true, "1_2": true, "2_1": true, "2_2": true, "3_1": true, "3_2": true,
		"4_1": true, "4_2": true, "5_1": true, "5_2": true, "6_1": true, "6_2": true}
	_mark("maestra", _has(Logros.evaluar(12, todos, seis), [Logros.MAESTRA_ID, "bosque_6"]))

	# --- Listado del panel (23 logros) ---
	var nombres := ["Valle Adormecido", "Bosque Susurrante", "Notas Danzantes", "Ruinas del Sol", "Santuario Espiral", "Jardines Flotantes"]
	var lista := Logros.listar(13, ["chispa", "hito_1", "perfecto_1", "completo_1"], nombres)
	_mark("lista_23", lista.size() == 23)
	_mark("lista_chispa_ok", bool(lista[0].conseguido))
	_mark("lista_perfecto1_ok", bool(lista[12].conseguido))
	_mark("lista_completo1_ok", bool(lista[16].conseguido))
	_mark("lista_bosque1_off", not bool(lista[6].conseguido))

	# --- Nombres ---
	_mark("nombre_chispa", Logros.nombre(Logros.APERTURA_ID) == Logros.APERTURA_NOMBRE)
	_mark("nombre_hito3", Logros.nombre("hito_3") == Logros.HITOS_NOMBRES[2])
	_mark("nombre_perfecto2", Logros.nombre("perfecto_2") == Logros.PERFECTO_NOMBRES[1])
	_mark("nombre_maestra", Logros.nombre(Logros.MAESTRA_ID) == Logros.MAESTRA_NOMBRE)

	# --- Panel de logros (LogrosOverlay): construye las 23 filas ---
	var panel := LogrosOverlay.new()
	add_child(panel)
	await get_tree().process_frame
	panel.build(["chispa", "hito_1", "perfecto_1", "completo_1"], nombres)
	await get_tree().process_frame
	var filas := 0
	for c in panel.get_node("Caja/Scroll/Filas").get_children():
		if c is HBoxContainer:
			filas += 1
	_mark("panel_23_filas", filas == 23)
	panel.queue_free()

	print("logros_smoke: %d PASS / %d FAIL" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _mark(name: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: " + name)

func _has(arr: Array, needed: Array) -> bool:
	for n in needed:
		if not arr.has(n):
			return false
	return true
