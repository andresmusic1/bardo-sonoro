extends Node
## Smoke de protas seleccionables (R13): lista de 5, sprites generados,
## selector del titulo, aplicacion al jugador, persistencia y sello 21.

var _fails: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails.append(msg)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _ready() -> void:
	_check(Player.PROTAS.size() == 5, "hay 5 protas listados")
	for p in Player.PROTAS:
		var id: String = p[0]
		for suf in ["idle", "glow", "walk"]:
			_check(ResourceLoader.exists("res://assets/sprites/" + id + "_" + suf + ".png"),
				"existe sprite " + id + "_" + suf)
	_check(SaveSystem.SAVE_BUILD == 30, "SAVE_BUILD es 30")

	# Los protas del mapa comparten altura de lienzo. `prep_sprite.py --scale 2`
	# los saca a 216 px y se ven 2x mas altos que el bardo en el mundo: medir aqui.
	var ref_h: int = (load("res://assets/sprites/bardo_idle.png") as Texture2D).get_height()
	for p in Player.PROTAS:
		for suf in ["idle", "glow", "walk"]:
			var tex: Texture2D = load("res://assets/sprites/" + p[0] + "_" + suf + ".png")
			_check(tex.get_height() == ref_h,
				p[0] + "_" + suf + " mide " + str(tex.get_height()) + " px, deberia " + str(ref_h))

	_test_title_picker()
	await _frames(2)
	_test_game_prota()
	_test_save_prota()
	_test_fallback()

	if _fails.is_empty():
		print("PROTAS_SMOKE PASS=5")
		get_tree().quit(0)
	else:
		for f in _fails:
			print("SMOKE FAIL: " + f)
		print("PROTAS_SMOKE FAIL=" + str(_fails.size()))
		get_tree().quit(1)


func _test_title_picker() -> void:
	var t: Control = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(t)
	var row: Node = t.get_node("Center/Caja/ProtaPicker/ProtaRow")
	_check(row != null, "el titulo tiene la fila de protas")
	if row != null:
		var buttons: Array = []
		for c in row.get_children():
			if c is Button:
				buttons.append(c)
		_check(buttons.size() == 5, "5 botones de prota en el titulo")
		for b in buttons:
			var bb := b as Button
			_check((bb.icon != null) and String((bb.icon as Texture2D).resource_path).ends_with("_card.png"),
				"cada prota tiene su tarjeta encajada")
			_check(String(bb.text) == "", "los botones no muestran etiquetas de texto")
			_check(bb.custom_minimum_size == Vector2(130.0, 170.0), "los 5 recuadros son del mismo tamano")
		_check(String(SaveSystem.selected_prota) == "bardo", "el bardo pelirrojo es la opcion inicial")
		(t as TitleScreen)._select_prota(2)
		_check(String(SaveSystem.selected_prota) == "prota_3", "elegir prota_3 lo guarda en SaveSystem")
	remove_child(t)
	t.queue_free()


func _test_game_prota() -> void:
	SaveSystem.pending_load = {}
	SaveSystem.selected_prota = "prota_3"
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await _frames(5)
	_check(String(gm._prota) == "prota_3", "el juego arranca con el prota elegido")
	var spr: AnimatedSprite2D = gm.player._sprite
	var tex: Texture2D = spr.sprite_frames.get_frame_texture("idle", 0)
	_check(String(tex.resource_path).ends_with("prota_3_idle.png"),
		"el sprite del jugador es el prota elegido")
	gm.queue_free()


func _test_save_prota() -> void:
	var was: bool = SaveSystem.enabled
	SaveSystem.enabled = true
	SaveSystem.save_game(0, [], "", true, "prota_5")
	var d: Dictionary = SaveSystem.load_game()
	_check(String(d.get("prota", "")) == "prota_5", "el guardado conserva el prota")
	SaveSystem.delete_save()
	SaveSystem.enabled = was
	_check(String(SaveSystem.load_game().get("prota", "")) == "", "sin guardado no hay prota pendiente")


func _test_fallback() -> void:
	var sf: SpriteFrames = Player.shared_frames("prota_99")
	_check(sf.has_animation("idle"), "un prota inexistente cae al bardo procedural")
