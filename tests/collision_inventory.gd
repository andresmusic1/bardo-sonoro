extends Node
## Inventario de colisiones: lista TODOS los StaticBody2D del mundo con su
## forma y posicion, y comprueba si cada uno corresponde a un muro 'W' de la
## cuadrícula. Un StaticBody2D que no corresponda a un 'W' es una barrera
## invisible; un 'W' sin cuerpo visible seria un muro dibujado sin colision.

const CELL := 48


func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	var world = gm.get_node_or_null("WorldMap")
	for zi in gm.get("zones").size():
		if zi > 0:
			gm.call("_travel_next")
			await get_tree().create_timer(1.8).timeout
		var grid: Array[String] = world.get("grid")
		var h := grid.size()
		var w := grid[0].length()
		var walls: Dictionary = {}
		for y in h:
			for x in w:
				if grid[y][x] == "W":
					walls["%d,%d" % [x, y]] = true
		var bodies := 0
		var rogue: Array[String] = []
		var covered: Dictionary = {}
		for node in world.get_children():
			if not (node is StaticBody2D):
				continue
			bodies += 1
			var pos: Vector2 = node.global_position
			var cell := Vector2i(int(pos.x / CELL), int(pos.y / CELL))
			var key := "%d,%d" % [cell.x, cell.y]
			var desc := ""
			for child in node.get_children():
				if child is CollisionShape2D and child.shape != null:
					var s: Shape2D = child.shape
					desc = s.get_class() + " " + str(s.get("size")) + " r=" + str(s.get("radius"))
			if walls.has(key):
				covered[key] = true
			else:
				rogue.append("%s en celda %s pos=%s (%s)" % [node.get_name(), key, pos, desc])
		var uncovered: Array[String] = []
		for key in walls:
			if not covered.has(key):
				uncovered.append(key)
		print("ZONA ", world.get("zone_name"), " muros_grid=", walls.size(),
			" cuerpos=", bodies, " cubiertos=", covered.size(),
			" sin_cuerpo=", uncovered.size(), " fuera_de_muro=", rogue.size())
		for e in rogue.slice(0, 12):
			print("   ROGUE ", e)
		for e in uncovered.slice(0, 12):
			print("   SIN_CUERPO ", e)
		# areas (portales/NPC/puerta): no bloquean, pero se listan con su radio
		for node in world.get_children():
			if node is Area2D:
				var r := ""
				for child in node.get_children():
					if child is CollisionShape2D and child.shape is CircleShape2D:
						r = str((child.shape as CircleShape2D).radius)
				print("   AREA ", node.get_name(), " pos=", node.global_position, " radio=", r)
	get_tree().quit(0)
