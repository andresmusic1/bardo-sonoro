extends Node
## Diagnostico de la "barrera invisible": barre todas las celdas transitable
## de las 3 zonas y comprueba, con move_and_slide real, si el disco del
## bardo puede salir de cada celda en las 8 direcciones y si puede ENTRAR
## en cada celda desde cada vecino. Informa quien bloquea (StaticBody2D =
## muro, Area2D = portal/NPC).

const CELL := 48.0
const DSE := Vector2(0.70710678, 0.70710678)
const DNE := Vector2(0.70710678, -0.70710678)
const DSO := Vector2(-0.70710678, 0.70710678)
const DNO := Vector2(-0.70710678, -0.70710678)
const NAMES := ["E", "S", "O", "N", "SE", "NE", "SO", "NO"]
const DIRS: Array[Vector2] = [
	Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP, DSE, DNE, DSO, DNO,
]


var player_ref: CharacterBody2D


func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	var player: CharacterBody2D = gm.get_node_or_null("Player")
	player_ref = player
	var world = gm.get_node_or_null("WorldMap")
	if player == null or world == null:
		push_error("faltan nodos")
		get_tree().quit(1)
		return
	print("RADIO colision=", (player.get_node("CollisionShape2D") as CollisionShape2D).shape.radius)
	# Acotado a la zona 0 (pendiente ronda 30): con 6 zonas el barrido
	# move_and_slide se desbordaba (405+ celdas x 8 direcciones).
	for zi in 1:
		var grid: Array[String] = world.get("grid")
		var h := grid.size()
		var w := grid[0].length()
		player.enabled = false
		var in_fail: Array[String] = []
		var stuck: Array[String] = []
		for y in h:
			for x in w:
				if grid[y][x] == "W":
					continue
				for d in DIRS:
					var t := Vector2i(x, y) + Vector2i(int(round(d.x)), int(round(d.y)))
					if not (0 <= t.x and 0 <= t.y and t.x < w and t.y < h):
						continue
					if grid[t.y][t.x] == "W":
						continue   # hacia un muro: debe parar, no es barrera
					var disp := _step(player_ref, _cell_center(Vector2i(x, y)), d, CELL)
					if disp.length() < 32.0:
						in_fail.append("(%d,%d)->(%d,%d) %s avanzo %.1f" % [x, y, t.x, t.y, _dir_name(d), disp.length()])
		for y in range(1, h - 1):
			for x in range(1, w - 1):
				if grid[y][x] != "." and grid[y][x] != "P":
					continue   # portales y puertas se miden aparte
				if (x % 2) + (y % 2) > 1:
					continue
				var p0 := _cell_center(Vector2i(x, y))
				for di in DIRS.size():
					var disp2 := _step(player_ref, p0, DIRS[di], 120.0, 240)
					if disp2.length() < 60.0:
						stuck.append("(%d,%d) %s avanzo %.1f" % [x, y, NAMES[di], disp2.length()])
		var punches: Array[String] = []
		for y in range(1, h - 1):
			var run_start := -1
			for x in range(1, w - 1):
				if grid[y][x] != "." and grid[y][x] != "P":
					if run_start >= 0:
						_dig(grid, world, punches, run_start, x - 1, y)
						run_start = -1
					continue
					if run_start < 0:
						run_start = x
			if run_start >= 0:
				_dig(grid, world, punches, run_start, w - 2, y)
				print("ZONA ", world.get("zone_name"), " travesias_fallidas=", punches.size(), " ENTRADA bloqueada=", in_fail.size(),
			" puntos_atascados=", stuck.size())
		for e in punches:
			print("   TRV ", e)
		for e in in_fail.slice(0, 10):
			print("   EN ", e)
		for e in stuck.slice(0, 10):
			print("   AT ", e)
	get_tree().quit(0)


func _cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _step(player: CharacterBody2D, from: Vector2, dir: Vector2, dist: float, frames: int = 30) -> Vector2:
	for i in 4:
		player.global_position = from
		player.velocity = Vector2.ZERO
		player.move_and_slide()
	var moved := Vector2.ZERO
	var hits := 0
	var blocker := ""
	for i in frames:
		player.velocity = dir * 300.0
		player.move_and_slide()
		moved = player.global_position - from
		for k in player.get_slide_collision_count():
			var c := player.get_slide_collision(k)
			hits += 1
			var col: Object = c.get_collider()
			if col != null:
				blocker = col.get_class()
		if moved.length() >= dist:
			break
	return moved


func _dir_name(d: Vector2) -> String:
	var names := {
		Vector2.RIGHT: "E", Vector2.DOWN: "S", Vector2.LEFT: "O", Vector2.UP: "N",
		DSE: "SE", DNE: "NE", DSO: "SO", DNO: "NO",
	}
	return names.get(d, "?")


## Recorre una fila libre de extremo a extremo empujando en diagonal y en
## horizontal: si el radio engancha en una esquina cóncava, no llega.
func _dig(grid: Array[String], world, punches: Array[String], x0: int, x1: int, y: int) -> void:
	if x1 - x0 < 2:
		return
	var dist := (x1 - x0) * CELL
	for mode in 2:
		var dir := Vector2.RIGHT if mode == 0 else Vector2(0.7071, -0.7071)
		var p0 := _cell_center(Vector2i(x0, y))
		var disp := _step(player_ref, p0, dir, dist, 400)
		if mode == 1:
			disp = _step(player_ref, p0 + Vector2(0, 6), dir, dist, 400)
		if disp.x < dist - CELL:
			punches.append("fila %d %d->%d modo %d avanzo x=%.1f de %.1f" % [y, x0, x1, mode, disp.x, dist])
