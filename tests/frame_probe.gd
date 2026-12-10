extends Node
## Sonda de geometria: el rectangulo de muros debe coincidir con el area de la
## carta de fondo y con lo que la camara deja ver.
##
## Imprime por zona:
##   - rect de la carta en coordenadas del mundo (pos + tex * escala)
##   - rect que ocupan las celdas "W" (min/max) y cantidad de "W" interiores
##   - rect caminable (celdas distintas de "W")
##   - limites de la camara y los 4 huecos marco-vs-visible (px)

const CELL := 48

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	for i in 3:
		_probe(gm)
		var prev: String = gm.world.zone_name
		# Ronda 35: aparcar donde los PIES pisan el umbral (no en la celda "X").
		gm.player.position = Threshold.stand_at(gm.player, gm.world.gate_base_y, gm.world.gate_center_x)
		var g := 0.0
		while gm.world.zone_name == prev and g < 20.0:
			await get_tree().create_timer(0.1).timeout
			g += 0.1
		await get_tree().create_timer(1.2).timeout
	print("FRAME PROBE DONE")
	get_tree().quit()

func _probe(gm) -> void:
	var fondo = gm.world.get_node("Fondo")
	var tex = fondo.get_texture()
	var card: String = tex.resource_path.get_file()
	var s: float = fondo.scale.x
	var c0: Vector2 = fondo.position
	var c1: Vector2 = fondo.position + Vector2(tex.get_width(), tex.get_height()) * s

	var grid: Array[String] = gm.world.grid
	var rows: int = grid.size()
	var cols: int = grid[0].length()
	var wminx := 1e18
	var wmaxx := -1e18
	var wminy := 1e18
	var wmaxy := -1e18
	var wtot := 0
	var interior := 0
	var fminx := 1e18
	var fmaxx := -1e18
	var fminy := 1e18
	var fmaxy := -1e18
	for y in rows:
		for x in cols:
			if grid[y][x] == "W":
				wtot += 1
				wminx = minf(wminx, float(x * CELL))
				wmaxx = maxf(wmaxx, float((x + 1) * CELL))
				wminy = minf(wminy, float(y * CELL))
				wmaxy = maxf(wmaxy, float((y + 1) * CELL))
				if x > 0 and x < cols - 1 and y > 0 and y < rows - 1:
					interior += 1
			else:
				fminx = minf(fminx, float(x * CELL))
				fmaxx = maxf(fmaxx, float((x + 1) * CELL))
				fminy = minf(fminy, float(y * CELL))
				fmaxy = maxf(fmaxy, float((y + 1) * CELL))

	# Area del mundo que de verdad se ve: la camara esta fija en el centro de la
	# zona y lo que cabe es viewport/zoom (zoom>1 recorta cantos, no ensancha).
	var cam: Camera2D = gm.camera
	var vp := Vector2(
		float(ProjectSettings.get_setting("display/window/size/viewport_width")),
		float(ProjectSettings.get_setting("display/window/size/viewport_height")))
	var z: float = cam.zoom.x
	var ctr: Vector2 = gm.world.world_size * 0.5
	var half: Vector2 = vp / (z * 2.0)
	var vis := Rect2(ctr - half, half * 2.0)

	# Hueco entre el marco de muros y cada canto de lo visible (0 = pegado).
	var dx0: float = vis.position.x - wminx
	var dx1: float = wmaxx - vis.end.x
	var dy0: float = vis.position.y - wminy
	var dy1: float = wmaxy - vis.end.y
	# La carta debe cubrir todo lo visible (si no, se ve fondo negro).
	var cubre: bool = bool(c0.x <= vis.position.x + 0.5 and c1.x >= vis.end.x - 0.5
		and c0.y <= vis.position.y + 0.5 and c1.y >= vis.end.y - 0.5)
	var coincide_x: bool = bool(absf(wminx - c0.x) <= 1.0 and absf(wmaxx - c1.x) <= 1.0)
	var ok: bool = bool(dx0 >= -1.0 and dx1 >= -1.0 and dy0 >= -1.0 and dy1 >= -1.0
		and cubre and coincide_x and interior == 0)
	print("FRAME zone=", gm.world.zone_name, " carta=", card,
		" grid=", cols, "x", rows, " mundo=", gm.world.world_size, " zoom=", z,
		" visible=[", vis.position, " -> ", vis.end, "]",
		" carta_rect=[", c0, " -> ", c1, "] escala=", s,
		" muro_rect=[", wminx, ",", wminy, " -> ", wmaxx, ",", wmaxy, "] muros=", wtot,
		" muros_interiores=", interior,
		" caminable=[", fminx, ",", fminy, " -> ", fmaxx, ",", fmaxy, "]",
		" marco_fuera_de_visible=[%.1f,%.1f,%.1f,%.1f]" % [dx0, dx1, dy0, dy1],
		" carta_cubre_visible=", cubre, " muro_coincide_carta_x=", coincide_x,
		" OK=", ok)
