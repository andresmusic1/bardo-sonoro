class_name WorldMap
extends Node2D
## Construye una zona a partir de un ZoneData: un TileMapLayer real cuyos
## tiles (suelo/muro) se generan por codigo con la paleta de la zona, mas
## colisiones StaticBody2D por muro. Registra spawn (P), puertas (X) y
## portales (1..9). No usa assets externos.

const CELL := 48

signal gate_entered()   # el bardo toco la puerta dorada (viaje de zona)
signal return_entered()  # el bardo bajo al centro inferior (vuelta al bosque anterior)
signal npc_entered(npc: BardNpc)   # el bardo se acerca a un NPC

var spawn_point := Vector2.ZERO        # aparicion del bardo
var gate_position := Vector2.INF       # puerta a la siguiente zona (INF = no hay)
var gate_touch_position := Vector2.INF # centro del area de contacto (el panel visible)
## Linea del umbral de la puerta de viaje (ronda 35): el bardo viaja cuando
## sus PIES dibujados quedan sobre `gate_base_y`, dentro del ancho del vano.
var gate_base_y := 0.0
var gate_center_x := 0.0
var gate_half_w := 0.0
var portal_spawns: Dictionary = {}     # (numero-1) -> Vector2
var world_size := Vector2.ZERO         # tamano de la zona en pixeles
var zone_name := ""
var challenge_ids: Array[int] = []     # reto que asigna cada numero de portal
var grid: Array[String] = []           # cuadrícula activa (para el minimapa)
var floor_color := Color(0.115, 0.13, 0.2)
var wall_color := Color(0.23, 0.26, 0.4)
var accent_color := Color(0.32, 0.35, 0.52)

var _zone: ZoneData
var _built: Array[Node] = []  # nodos generados (muros, puertas y NPCs)


## Carga completa de una zona: borra la anterior y reconstruye todo.
func load_zone(zone: ZoneData) -> void:
	for node in _built:
		# free() inmediato (no queue_free): asi los nodos nuevos de esta misma
		# llamada pueden reusar nombres como "Tiles" o "Portal_2".
		remove_child(node)
		node.free()
	_built.clear()
	portal_spawns.clear()
	gate_position = Vector2.INF
	gate_touch_position = Vector2.INF
	zone_name = zone.zone_name
	# Nombre alternativo segun el nivel pedagógico elegido (la imagen no cambia).
	var nivel := SaveSystem.get_nivel()
	if zone.zone_names.has(nivel):
		zone_name = String(zone.zone_names[nivel])
	challenge_ids = zone.challenge_ids
	grid = zone.grid
	floor_color = zone.floor_color
	wall_color = zone.wall_color
	accent_color = zone.accent_color
	_zone = zone
	if zone.grid.is_empty():
		return
	world_size = Vector2(zone.grid[0].length(), zone.grid.size()) * float(CELL)

	_add_background(zone)

	# Ronda 40: el anillo de muros ya NO se pinta como tiles — ese era el
	# "marco" que delimitaba cada bosque sobre la ilustración. Los muros
	# quedan solo como colisión (_add_wall) y la imagen del fondo se ve
	# completa, sin límites visibles (pedido del usuario).
	for y in zone.grid.size():
		var row := zone.grid[y]
		for x in row.length():
			var cell_char: String = row[x]
			if cell_char == "W":
				_add_wall(Vector2i(x, y))
				continue
			var center := (Vector2(x, y) + Vector2(0.5, 0.5)) * float(CELL)
			if cell_char == "P":
				spawn_point = center
			elif cell_char == "X":
				gate_position = center
				_add_gate(center)
			elif cell_char.is_valid_int() and int(cell_char) > 0:
				portal_spawns[int(cell_char) - 1] = center

	_build_npcs(zone)

	# El bardo aparece SIEMPRE abajo y centrado en el escenario: al empezar la
	# partida y cada vez que sale de una puerta (game_main._load_zone usa
	# spawn_point en los dos casos). La casilla 'P' de la grilla queda como
	# referencia decorativa: las tres zonas deben recibir al jugador en el
	# mismo punto, pegado al borde inferior del dibujo.
	spawn_point = _bottom_center_spawn()

	_add_return_portal()


## Caminar hacia arriba desde la penultima fila de la columna central hasta
## encontrar la primera casilla transitable: el bardo queda lo mas abajo
## posible sin meterse dentro del muro perimetral.
func _bottom_center_spawn() -> Vector2:
	var cols: int = int(world_size.x / float(CELL))
	var rows: int = int(world_size.y / float(CELL))
	var col: int = cols / 2
	for row in range(rows - 2, 0, -1):
		if grid[row][col] != "W":
			return (Vector2(col, row) + Vector2(0.5, 0.5)) * float(CELL)
	return world_size * 0.5


## Bardos NPC definidos en la zona: clave "x,y" de la cuadrícula -> NpcData.
func _build_npcs(zone: ZoneData) -> void:
	for key: String in zone.npcs:
		var data: NpcData = zone.npcs[key]
		if data == null:
			continue
		var parts: PackedStringArray = key.split(",")
		if parts.size() != 2:
			push_warning("Clave de NPC invalida '%s' en '%s'." % [key, zone.zone_name])
			continue
		var center := (Vector2(int(parts[0]), int(parts[1])) + Vector2(0.5, 0.5)) * float(CELL)
		var npc := BardNpc.new()
		npc.name = "NPC"
		npc.data = data
		npc.position = center
		npc.greeted.connect(func(n: BardNpc) -> void: npc_entered.emit(n))
		npc.add_to_group("npcs")
		add_child(npc)
		_built.append(npc)


## Puerta de viaje: Area2D con la ilustracion de la puerta musical (PNG del
## paquete MAES, vista a 120 px, coherente con bardo 108 y tarjeta 150);
## emite gate_entered al tocarla.
##
## El area de contacto NO es la celda: se calcula a partir del panel visible de
## puerta.png (su cuerpo opaco), asi el viaje se dispara al pisar la puerta que
## se ve en pantalla y no al pasar rozando la celda junto a ella.
const ART_BODY := Rect2(247, 37, 760, 1211)   # cuerpo opaco de puerta.png (lienzo 1254)

func _add_gate(center: Vector2) -> void:
	var gate := ThresholdTrigger.new()
	gate.name = "Gate"
	gate.position = center
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	cs.shape = shape
	gate.add_child(cs)

	# El PNG de puerta mide 1254 px de lado. La escala y el desplazamiento los
	# declara cada zona (gate_art_scale / gate_art_offset) para que el dibujo
	# calce sobre la puerta ilustrada en su carta, no solo sobre la celda.
	var art := Sprite2D.new()
	art.name = "PuertaArt"
	art.texture = load("res://assets/cards/puerta.png")
	var sc: float = _zone.gate_art_scale if _zone != null else 0.0957
	art.scale = Vector2(sc, sc)
	art.position = _zone.gate_art_offset if _zone != null else Vector2(0, -6)
	gate.add_child(art)

	# Panel visible de la puerta en coordenadas de la zona. El sprite esta
	# centrado: el cuerpo opaco va de (247,37) a (1007,1248) del lienzo 1254.
	var mid: float = float(art.texture.get_width()) * 0.5
	var b0: Vector2 = center + art.position + (ART_BODY.position - Vector2(mid, mid)) * sc
	var b1: Vector2 = center + art.position + (ART_BODY.end - Vector2(mid, mid)) * sc
	# Zona de contacto: el ancho exacto del panel, desde su base hacia arriba
	# (1 celda y media). Asi hay que pararse sobre la puerta dibujada.
	var touch_h: float = minf(CELL * 1.5, b1.y - b0.y)
	var touch := Rect2(b0.x, b1.y - touch_h, b1.x - b0.x, touch_h)
	shape.size = touch.size
	cs.position = touch.get_center() - center
	gate_touch_position = touch.get_center()
	# Umbral (ronda 35): la linea que deben pisar los PIES del bardo es la base
	# del panel dibujado. El Area2D queda solo como detector de cercania.
	gate_base_y = b1.y
	gate_center_x = (b0.x + b1.x) * 0.5
	gate_half_w = (b1.x - b0.x) * 0.5
	gate.configure(gate_base_y, gate_center_x, gate_half_w)
	gate.triggered.connect(func(_body: Node2D) -> void:
		gate_entered.emit()
	)
	add_child(gate)
	_built.append(gate)


## Imagen del bosque como suelo de la zona. Se centra sobre el centro de la
## zona (no sobre la pantalla) y se escala para cubrir el area visible con el
## zoom de la camara fija, asi la ilustracion coincide con la cuadrícula y no
## "flota" desplazada. Se agrega antes del tilemap, asi muros, portales y NPCs
## se dibujan encima.
func _add_background(zone: ZoneData) -> void:
	if zone.card == "":
		return
	var tex: Texture2D = load(zone.card)
	if tex == null:
		return
	var vsize := Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	# La carta se escala para cubrir el RECTANGULO DE LA ZONA (world_size), no la
	# ventana: asi el limite de los muros coincide con el borde del dibujo. Con
	# la ventana se desbordaba (en Bosque sobresalia 202 px por arriba y por
	# abajo) y el marco caia sobre el agua y el cielo pintados.
	var z := maxf(1.0, maxf(world_size.x / vsize.x, world_size.y / vsize.y))
	var bg := Sprite2D.new()
	bg.name = "Fondo"
	bg.centered = false
	bg.texture = tex
	var s := maxf(world_size.x / tex.get_width(), world_size.y / tex.get_height())
	bg.scale = Vector2(s, s)
	bg.position = world_size * 0.5 - Vector2(tex.get_width(), tex.get_height()) * s * 0.5
	add_child(bg)
	_built.append(bg)


## Portal invisible de REGRESO: franja central del borde inferior. El bardo
## vuelve al bosque anterior al bajar a lo mas bajo del centro (pies sobre el
## umbral). No tiene dibujo: es solo area de contacto + umbral de pies.
func _add_return_portal() -> void:
	var ret := ThresholdTrigger.new()
	ret.name = "ReturnPortal"
	var base_y := world_size.y - 11.0          # pies al fondo (collision_radio 11)
	var center_x := world_size.x * 0.5
	var half_w := world_size.x / 6.0           # tercio central del ancho
	ret.position = Vector2(center_x, world_size.y - float(CELL))
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(half_w * 2.0, float(CELL) * 1.5)
	cs.shape = shape
	ret.add_child(cs)
	ret.configure(base_y, center_x, half_w)
	ret.triggered.connect(func(_body: Node2D) -> void:
		return_entered.emit()
	)
	add_child(ret)
	_built.append(ret)


func _add_wall(cell: Vector2i) -> void:
	var body := StaticBody2D.new()
	body.position = (Vector2(cell) + Vector2(0.5, 0.5)) * float(CELL)
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(CELL, CELL)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_built.append(body)
