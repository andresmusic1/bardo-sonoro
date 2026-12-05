class_name Minimap
extends Control
## Minimapa de la zona actual: pinta la cuadrícula de WorldMap en miniatura
## con su paleta, los portales (azul/morado = dormido, verde = despierto),
## la puerta dorada y un punto blanco con el bardo. Llama refresh() cada vez
## que cambia la zona (lo hace GameMain).

const PX := 5.0   # pixels de pantalla por casilla del mapa

var _world: WorldMap
var _player: Player
var _grid: Array[String] = []
var _floor := Color(0.10, 0.11, 0.15)
var _wall := Color(0.30, 0.33, 0.45)
var _accent := Color(0.5, 0.55, 0.7)


func setup(world: WorldMap, player: Player) -> void:
	_world = world
	_player = player


## Vuelve a leer cuadrícula y paleta del mundo (tras cada load_zone).
func refresh() -> void:
	if _world == null:
		return
	_grid = _world.grid
	_floor = _world.floor_color
	_wall = _world.wall_color
	_accent = _world.accent_color
	var cols := 0
	for row in _grid:
		cols = maxi(cols, row.length())
	size = Vector2(cols, _grid.size()) * PX
	queue_redraw()


func _process(_delta: float) -> void:
	# El punto del bardo se mueve: repintar (es un dibujito chico, sale barato).
	if not _grid.is_empty():
		queue_redraw()


func _draw() -> void:
	if _grid.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
	for y in _grid.size():
		var row := _grid[y]
		for x in row.length():
			var c := _floor if row[x] != "W" else _wall
			draw_rect(Rect2(Vector2(x, y) * PX, Vector2(PX, PX)), c)

	# Puerta dorada (X) como rombo: en el punto donde de verdad se viaja
	# (el panel dibujado), no en el centro de la celda.
	if _world.gate_position != Vector2.INF:
		var anchor: Vector2 = _world.gate_touch_position
		if anchor == Vector2.INF:
			anchor = _world.gate_position
		var g := anchor / float(_world.CELL) * PX
		var pts := PackedVector2Array([
			g + Vector2(0, -4), g + Vector2(3, 0), g + Vector2(0, 4), g + Vector2(-3, 0),
		])
		draw_colored_polygon(pts, Color(1.0, 0.85, 0.4))

	# Portales: verde si ya despertaron.
	for child in _world.get_children():
		if child is ChallengePortal:
			var p: ChallengePortal = child
			if p.locked_hidden:
				continue   # la puerta secreta no se delata en el minimapa
			var at := p.position / float(_world.CELL) * PX
			var col := Color(0.45, 0.9, 0.55) if p.activated else \
				(Color(0.75, 0.38, 0.9) if p.challenge != null and p.challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM else Color(0.4, 0.75, 1.0))
			draw_circle(at, 2.6, col)

	# El bardo, punto blanco con contorno.
	if _player != null:
		var pp := _player.position / float(_world.CELL) * PX
		draw_circle(pp, 2.6, Color(0, 0, 0, 0.6))
		draw_circle(pp, 1.8, Color(1, 1, 1))

	# Borde con el acento de la zona.
	draw_rect(Rect2(Vector2.ZERO, size), _accent, false, 1.0)
