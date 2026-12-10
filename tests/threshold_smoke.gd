extends Node
## Prueba headless (ronda 35): disparo por ALINEACION DE PIES en puertas y
## portales de minijuego.
##
##  (1) Threshold.feet_of mide la base del sprite DIBUJADO (los pies), no la
##      base de la colision: con el bardo deben diferir ~57 px (colision en
##      origen-9, sprite en origen+48).
##  (2) Por cada portal de cada zona, geometria pura: los pies sobre la base de
##      la ilustracion DISPARAN; 20 px encima o debajo NO; fuera del ancho NO.
##  (3) Integracion con el primer portal de la zona: la senal `entered` se emite
##      solo cuando los pies pisan la base (handlers del juego desconectados
##      para que la prueba sea determinista).

const OFF_BY := 20.0        # pies fuera de la franja
const SIDE := 60.0          # fuera del ancho del dibujo
const FEET_OFF := 48.0      # pies dibujados = origen + 48 (medido, no supuesto)

var _pass := 0
var _fail := 0


func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	# (1) Geometria de los pies del bardo.
	var feet: Vector2 = Threshold.feet_of(gm.player)
	var col := _collision_bottom(gm.player)
	print("THRESHOLD player=", gm.player.position, " feet=", feet, " colision=", col)
	_mark("pies_son_base_del_sprite", absf(feet.y - (gm.player.position.y + FEET_OFF)) <= 0.5)
	_mark("pies_difieren_de_colision", absf(feet.y - col.y) > 40.0)

	for i in 3:
		await _check_zone(gm)
	print("THRESHOLD PASS=", _pass, "/", _pass + _fail, " -> ", _fail == 0)
	get_tree().quit()


func _collision_bottom(body: Node2D) -> Vector2:
	for ch in body.get_children():
		if ch is CollisionShape2D:
			var cs: CollisionShape2D = ch
			var sh: Shape2D = cs.shape
			if sh is CircleShape2D:
				return cs.global_position + Vector2(0.0, cs.position.y + float((sh as CircleShape2D).radius))
	return body.global_position


func _mark(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("THRESHOLD ", label, "=", ok)


func _check_zone(gm) -> void:
	var zone: String = gm.world.zone_name
	# Determinismo: sin viaje ni dialogos a mitad de la prueba.
	if gm.world.gate_entered.is_connected(gm._travel_next):
		gm.world.gate_entered.disconnect(gm._travel_next)
	if gm.world.npc_entered.is_connected(gm._open_dialogue):
		gm.world.npc_entered.disconnect(gm._open_dialogue)

	var portals: Array = []
	for ch in gm.world.get_children():
		if String(ch.name).begins_with("Portal_"):
			portals.append(ch)
	print("THRESHOLD zone=", zone, " portales=", portals.size())

	# (2) Geometria pura sobre TODOS los portales.
	for p in portals:
		var base_y: float = p.global_position.y + ChallengePortal.ART_HALF
		var cx: float = p.global_position.x
		var half_w: float = ChallengePortal.ART_HALF
		var on: Vector2 = Vector2(cx, base_y - FEET_OFF)
		gm.player.position = on
		var ok_on: bool = Threshold.feet_on_threshold(gm.player, base_y, cx, half_w, ChallengePortal.SIDE_MARGIN)
		gm.player.position = on + Vector2(0.0, -OFF_BY)
		var ok_above: bool = Threshold.feet_on_threshold(gm.player, base_y, cx, half_w, ChallengePortal.SIDE_MARGIN)
		gm.player.position = on + Vector2(0.0, OFF_BY)
		var ok_below: bool = Threshold.feet_on_threshold(gm.player, base_y, cx, half_w, ChallengePortal.SIDE_MARGIN)
		gm.player.position = on + Vector2(SIDE, 0.0)
		var ok_side: bool = Threshold.feet_on_threshold(gm.player, base_y, cx, half_w, ChallengePortal.SIDE_MARGIN)
		_mark("geometria." + zone + "." + String(p.name), ok_on and not ok_above and not ok_below and not ok_side)

	if portals.is_empty():
		return

	# (3) Integracion con el primer portal: la senal entered solo con los pies arriba.
	var p0 = portals[0]
	if p0.entered.is_connected(gm._open_challenge):
		p0.entered.disconnect(gm._open_challenge)
	var fired := {"n": 0}
	p0.entered.connect(func(_p) -> void: fired.n += 1)

	var base_y0: float = p0.global_position.y + ChallengePortal.ART_HALF
	var cx0: float = p0.global_position.x
	var on0 := Vector2(cx0, base_y0 - FEET_OFF)

	p0.rearm()
	gm.player.position = on0 + Vector2(0.0, -OFF_BY)
	await get_tree().create_timer(0.6).timeout
	_mark("portal_no_dispara_encima." + zone, fired.n == 0)

	p0.rearm()
	gm.player.position = on0
	await get_tree().create_timer(0.6).timeout
	_mark("portal_dispara_pisando_la_base." + zone, fired.n == 1)

	p0.rearm()
	gm.player.position = on0 + Vector2(SIDE, 0.0)
	await get_tree().create_timer(0.6).timeout
	_mark("portal_no_dispara_de_lado." + zone, fired.n == 1)

	# (4) RE-INGRESO sin rearm() explicito: al SALIR de la base el disparo se
	# rearma solo (flanco), asi el portal vuelve a abrirse cuando el jugador
	# regresa a pisarla. Es lo que permite re-ingresar a un minijuego resuelto
	# o no cuando se quiera.
	gm.player.position = on0 + Vector2(0.0, -OFF_BY)   # fuera de la base
	await get_tree().create_timer(0.6).timeout
	var n_before: int = fired.n
	gm.player.position = on0                              # pisa -> dispara (1)
	await get_tree().create_timer(0.6).timeout
	_mark("reingreso_pisa_dispara." + zone, fired.n == n_before + 1)
	gm.player.position = on0 + Vector2(0.0, -OFF_BY)   # sale (flanco: rearma)
	await get_tree().create_timer(0.6).timeout
	gm.player.position = on0                              # regresa -> dispara (2)
	await get_tree().create_timer(0.6).timeout
	_mark("reingreso_vuelve_dispara." + zone, fired.n == n_before + 2)