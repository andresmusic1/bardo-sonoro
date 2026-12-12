extends Node
## Quien bloquea el suelo: consulta fisica real (shape cast del disco del bardo)
## sobre cada celda transitable de las 3 zonas, en 8 direcciones y con radio 0
## (cuerpos solapados en reposo). Lista los StaticBody2D que interceptan.

const CELL := 48.0
const DIRS: Array[Vector2] = [
	Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP,
	Vector2(0.7071, 0.7071), Vector2(0.7071, -0.7071),
	Vector2(-0.7071, 0.7071), Vector2(-0.7071, -0.7071),
]
const NAMES := ["E", "S", "O", "N", "SE", "NE", "SO", "NO"]


func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	var world = gm.get_node_or_null("WorldMap")
	var space := get_world_2d().direct_space_state
	# Acotado a la zona 0 (pendiente ronda 30): con 6 zonas y ~340 celdas
	# transitables x 8 direcciones el barrido se desbordaba.
	for zi in 1:
		var grid: Array[String] = world.get("grid")
		var h := grid.size()
		var w := grid[0].length()
		var bodies: Dictionary = {}
		var hits: Dictionary = {}
		for y in h:
			for x in w:
				if grid[y][x] == "W":
					continue
				var c := (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
				var q := PhysicsShapeQueryParameters2D.new()
				var circle := CircleShape2D.new()
				circle.radius = 13.0
				q.shape = circle
				for d in DIRS:
					q.transform = Transform2D(0.0, c + d * 20.0)
					q.collide_with_bodies = true
					q.collide_with_areas = false
					q.max_results = 16
					for hit in space.intersect_shape(q, 16):
						var col: Object = hit.get("collider")
						if col == null:
							continue
						if col is Area2D:
							continue
						bodies[col.get_class() + ":" + col.get_name()] = true
						hits[col.get_class() + ":" + col.get_name()] = int(hits.get(col.get_class() + ":" + col.get_name(), 0)) + 1
				# radio pequeno en el centro: cuerpos que solapan suelo transitable
				var small := CircleShape2D.new()
				small.radius = 2.0
				q.shape = small
				q.transform = Transform2D(0.0, c)
				for hit in space.intersect_shape(q, 16):
					var col: Object = hit.get("collider")
					if col == null or col is Area2D:
						continue
					var k := "SOLAPA " + col.get_class() + ":" + col.get_name()
					bodies[k] = true
					hits[k] = int(hits.get(k, 0)) + 1
		print("ZONA ", world.get("zone_name"), " cuerpos que bloquean suelo=", bodies.size())
		for k in bodies:
			print("   ", k, " toques=", hits[k])
	get_tree().quit(0)
