extends Node

## Smoke del portal de regreso (vuelta al bosque anterior): existe, el spawn NO
## lo dispara, y bajar al centro inferior SI cambia de zona.

const CELL := 48

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	_mark("portal_existe", gm.world.get_node_or_null("ReturnPortal") != null)

	# el spawn (abajo-centro) NO debe disparar el regreso
	var zone0: String = gm.world.zone_name
	await get_tree().create_timer(0.8).timeout
	_mark("spawn_no_dispara", gm.world.zone_name == zone0)

	# bajar al centro inferior (pies sobre el umbral) SI dispara el regreso
	var ws: Vector2 = gm.world.world_size
	var base_y: float = ws.y - 11.0
	var thr: Vector2 = Threshold.stand_at(gm.player, base_y, ws.x * 0.5)
	gm.player.velocity = Vector2.ZERO
	gm.player.position = thr
	var waited := 0.0
	while gm.world.zone_name == zone0 and waited < 8.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	await get_tree().create_timer(1.4).timeout
	_mark("baja_centro_dispara", gm.world.zone_name != zone0)

	print("return_portal_smoke: %d PASS / %d FAIL" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _mark(name: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: " + name)
