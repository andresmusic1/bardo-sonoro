extends Node
## Prueba headless (ronda 35): la puerta de viaje se abre por ALINEACION DE PIES.
##
## Ronda 31 acerco el area de contacto al panel dibujado (antes el bardo viaja
## estando 30-40 px al lado). Ronda 35 cambia el CRITERIO: ya no basta con que
## el circulo de colision solape el area; el bardo viaja cuando sus PIES
## dibujados quedan sobre la base (umbral) del panel, dentro de +/- TOL px y
## del ancho del vano (ver scripts/core/threshold.gd).
##
## Comprueba por zona:
##  (a) el area de contacto sigue CONTENIDA en el panel visible,
##  (b) centrada en el panel (<=1 px),
##  (c) de pie 40 px a la IZQUIERDA/DERECHA del panel, con los pies en la
##      linea del umbral, NO viaja,
##  (e) con los pies 20 px POR ENCIMA del umbral NO viaja,
##  (f) con los pies 20 px POR DEBAJO del umbral NO viaja,
##  (d) con los pies SOBRE el umbral SII viaja (y cambia de zona).

const CELL := 48
const ART_BODY := Rect2(247, 37, 760, 1211)   # cuerpo opaco de puerta.png
const SIDE_OFFSET := 40.0
const OFF_BY := 20.0                          # pies fuera de la franja

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	for i in 3:
		await _check_zone(gm)
	print("GATE_TOUCH PASS=", _pass, "/", _pass + _fail, " -> ", _fail == 0)
	get_tree().quit()


## Panel visible de la puerta (en px de la zona), igual que lo calcula el motor.
func _panel(gm) -> Rect2:
	var art: Node = gm.world.get_node("Gate/PuertaArt")
	var mid: float = float(art.texture.get_width()) * 0.5
	var c: Vector2 = gm.world.gate_position
	var b0: Vector2 = c + art.position + (ART_BODY.position - Vector2(mid, mid)) * art.scale.x
	var b1: Vector2 = c + art.position + (ART_BODY.end - Vector2(mid, mid)) * art.scale.x
	return Rect2(b0, b1 - b0)


func _touch(gm) -> Rect2:
	var gate: Node = gm.world.get_node("Gate")
	var cs: CollisionShape2D = null
	for ch in gate.get_children():
		if ch is CollisionShape2D:
			cs = ch as CollisionShape2D
			break
	if cs == null or cs.shape == null:
		var names: Array[String] = []
		for ch in gate.get_children():
			names.append(String(ch.name))
		print("GATE_TOUCH sin_colision children=", names)
		return Rect2()
	var rect: RectangleShape2D = cs.shape as RectangleShape2D
	var p: Vector2 = cs.global_position
	return Rect2(p - rect.size * 0.5, rect.size)


func _shape_name(gm) -> String:
	var gate: Node = gm.world.get_node("Gate")
	for ch in gate.get_children():
		if ch is CollisionShape2D:
			return String(ch.name)
	return "-"


func _mark(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("GATE_TOUCH ", label, "=", ok)


func _park(gm, at: Vector2) -> void:
	gm.player.velocity = Vector2.ZERO
	gm.player.position = at


## Punto donde el bardo debe QUEDARSE PARA que sus pies pisen el umbral:
## el origen del nodo se calcula con la geometria real del sprite (los pies
## dibujados no son el origen: quedan 48 px por debajo).
func _threshold_point(gm, panel: Rect2) -> Vector2:
	return Threshold.stand_at(gm.player, panel.end.y, panel.get_center().x)


## Espera a que la zona cambie (o 8 s) y deja terminar el fundido.
func _wait_travel(gm, prev: String) -> bool:
	var waited := 0.0
	while gm.world.zone_name == prev and waited < 8.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	await get_tree().create_timer(1.4).timeout   # terminar el fundido
	return gm.world.zone_name != prev


func _check_zone(gm) -> void:
	var zone: String = gm.world.zone_name
	var panel := _panel(gm)
	var touch := _touch(gm)
	var thr := _threshold_point(gm, panel)
	var thr_cell := Vector2i(int(thr.x / CELL), int(thr.y / CELL))
	var thr_walkable: bool = gm.world.grid[thr_cell.y][thr_cell.x] != "W"
	print("GATE_TOUCH zone=", zone, " panel=[", panel.position, " -> ", panel.end,
		"] contacto=[", touch.position, " -> ", touch.end,
		"] shape_node=", _shape_name(gm), " celda=", gm.world.gate_position,
		" umbral=", thr, " umbral_caminable=", thr_walkable)

	_mark("dentro_del_panel." + zone, bool(
		touch.position.x >= panel.position.x - 0.5
		and touch.end.x <= panel.end.x + 0.5
		and touch.position.y >= panel.position.y - 0.5
		and touch.end.y <= panel.end.y + 0.5))
	_mark("mismo_ancho." + zone, bool(absf(touch.size.x - panel.size.x) <= 1.0))
	_mark("centrada." + zone, bool(absf(touch.get_center().x - panel.get_center().x) <= 1.0))
	_mark("umbral_caminable." + zone, thr_walkable)

	# (0) Aparicion del bardo: abajo y centrado, al iniciar y al salir de una
	# puerta. No debe caer sobre el area de contacto ni encima de un portal.
	var sp: Vector2 = gm.world.spawn_point
	_mark("spawn_abajo_centro." + zone, bool(
		gm.player.position.distance_to(sp) < 1.0
		and absf(sp.x - gm.world.world_size.x * 0.5) <= 1.0
		and sp.y <= gm.world.world_size.y - float(CELL)
		and sp.y >= gm.world.world_size.y - float(CELL) * 2.5))
	_mark("spawn_no_es_puerta." + zone, bool(
		not touch.has_point(sp) and not touch.has_point(sp + Vector2(0, 11))))
	var min_portal: float = 1e9
	for ch in gm.world.get_children():
		if String(ch.name).begins_with("Portal_"):
			min_portal = minf(min_portal, (ch as Node2D).position.distance_to(sp))
	print("GATE_TOUCH spawn=", sp, " portal_mas_cercano=", min_portal)
	_mark("spawn_lejos_de_portales." + zone, bool(min_portal > CELL * 1.2))

	# (c) a los lados del panel no debe viajar (pies SI sobre la linea del umbral)
	for side in [-1.0, 1.0]:
		var at := Vector2(
			thr.x + side * (touch.size.x * 0.5 + SIDE_OFFSET),
			thr.y)
		var cell := Vector2i(int(at.x / CELL), int(at.y / CELL))
		var walkable: bool = gm.world.grid[cell.y][cell.x] != "W"
		if not walkable:
			print("GATE_TOUCH lateral_caminable.", zone, "=false (lado bloqueado, se omite)")
			continue
		var prev: String = gm.world.zone_name
		_park(gm, at)
		await get_tree().create_timer(0.9).timeout
		_mark("no_viaja_lado." + zone, bool(gm.world.zone_name == prev))

	# (e)/(f) con los pies fuera de la franja del umbral no debe viajar
	for off in [-OFF_BY, OFF_BY]:
		var at2 := thr + Vector2(0.0, off)
		var cell2 := Vector2i(int(at2.x / CELL), int(at2.y / CELL))
		var walkable2: bool = gm.world.grid[cell2.y][cell2.x] != "W"
		if not walkable2:
			print("GATE_TOUCH vertical_caminable.", zone, "=false (se omite)")
			continue
		var prev3: String = gm.world.zone_name
		_park(gm, at2)
		await get_tree().create_timer(0.9).timeout
		var label := "no_viaja_encima" if off < 0.0 else "no_viaja_debajo"
		_mark(label + "." + zone, bool(gm.world.zone_name == prev3))

	# (d) con los pies SOBRE el umbral si viaja
	var prev2: String = gm.world.zone_name
	_park(gm, thr)
	_mark("viaja_sobre_el_umbral." + zone, await _wait_travel(gm, prev2))
