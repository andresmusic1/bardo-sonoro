extends Node
## Sonda de geometria (ronda 35): mide DONDE esta realmente el pie del bardo
## (base de la colision vs base del sprite dibujado) y donde queda la base del
## panel de la puerta, para poder alinearlos.
##
## Corre headless para los numeros; con FEET_SHOT=1 abre ventana y guarda dos
## capturas (user://feet_probe_col.png y feet_probe_sprite.png) con el bardo
## apoyado de dos formas distintas sobre la base de la puerta.

const ART_BODY := Rect2(247, 37, 760, 1211)   # cuerpo opaco de puerta.png


func _ready() -> void:
	SaveSystem.enabled = false
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout

	var player: Node2D = gm.get_node("Player")
	var sprite: Node = player.get_node("Bardo")
	print("FEET player.position=", player.position)

	# --- base de la colision ---
	var col_bottom := 0.0
	for ch in player.get_children():
		if ch is CollisionShape2D:
			var cs: CollisionShape2D = ch
			var sh: Shape2D = cs.shape
			var local_bottom := 0.0
			if sh is CircleShape2D:
				local_bottom = cs.position.y + float((sh as CircleShape2D).radius)
			elif sh is RectangleShape2D:
				local_bottom = cs.position.y + float((sh as RectangleShape2D).size.y) * 0.5
			col_bottom = player.position.y + local_bottom
			print("FEET colision=", cs.name, " pos=", cs.position,
				" forma=", sh.get_class(), " bottom_local=", local_bottom,
				" bottom_mundo=", col_bottom)

	# --- base del sprite dibujado ---
	var af: AnimatedSprite2D = sprite
	var tex: Texture2D = af.sprite_frames.get_frame_texture(af.animation, 0)
	var fh: float = float(tex.get_height())
	var fw: float = float(tex.get_width())
	var centered: bool = af.centered
	var off: Vector2 = af.offset
	var top_local := (-fh * 0.5 if centered else 0.0) + off.y
	var sprite_bottom := player.position.y + top_local + fh
	print("FEET sprite frame=", fw, "x", fh, " offset=", off, " centered=", centered,
		" top_local=", top_local, " bottom_mundo=", sprite_bottom,
		" anim=", af.animation)

	# --- base del panel de la puerta ---
	var art: Node = gm.world.get_node("Gate/PuertaArt")
	var mid: float = float(art.texture.get_width()) * 0.5
	var c: Vector2 = gm.world.gate_position
	var b0: Vector2 = c + art.position + (ART_BODY.position - Vector2(mid, mid)) * art.scale.x
	var b1: Vector2 = c + art.position + (ART_BODY.end - Vector2(mid, mid)) * art.scale.x
	print("FEET zona=", gm.world.zone_name, " celda=", c,
		" panel=[", b0, " -> ", b1, "] base_y=", b1.y, " ancho=", b1.x - b0.x)
	print("FEET delta_sprite_minus_base=", sprite_bottom - b1.y,
		" delta_colision_minus_base=", col_bottom - b1.y)

	if OS.get_environment("FEET_SHOT") != "":
		await _shoot(gm, player, b1)
	get_tree().quit(0)


## Dos capturas: el bardo con la BASE DE COLISION sobre la base de la puerta
## y con la BASE DEL SPRITE sobre la misma linea.
func _shoot(gm: Node, player: Node2D, base: Vector2) -> void:
	var art: Node = gm.world.get_node("Gate/PuertaArt")
	var mid: float = float(art.texture.get_width()) * 0.5
	var c: Vector2 = gm.world.gate_position
	var b0: Vector2 = c + art.position + (ART_BODY.position - Vector2(mid, mid)) * art.scale.x
	var b1: Vector2 = c + art.position + (ART_BODY.end - Vector2(mid, mid)) * art.scale.x
	var cx: float = (b0.x + b1.x) * 0.5

	var af: AnimatedSprite2D = player.get_node("Bardo")
	var fh: float = float(af.sprite_frames.get_frame_texture(af.animation, 0).get_height())
	var sprite_bottom_local: float = (-fh * 0.5 if af.centered else 0.0) + af.offset.y + fh

	for mode in ["col", "sprite"]:
		var feet_local: float = sprite_bottom_local if mode == "sprite" else -9.0
		player.velocity = Vector2.ZERO
		player.position = Vector2(cx, base.y - feet_local)
		await get_tree().create_timer(1.2).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png("user://feet_probe_%s.png" % mode)
		print("FEET_SHOT ", mode, " player.position=", player.position,
			" base_y=", base.y, " img=", img.get_width(), "x", img.get_height())