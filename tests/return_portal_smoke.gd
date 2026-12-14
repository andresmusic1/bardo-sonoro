extends Node

## Smoke del portal de regreso: existe, el spawn NO lo dispara, del PRIMER
## bosque no se vuelve a ninguna parte, y desde el segundo SI vuelve al anterior.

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

	# del PRIMER bosque (zona 0) el regreso NO debe llevar a ninguna parte
	var ws: Vector2 = gm.world.world_size
	var base_y: float = ws.y - 11.0
	var thr: Vector2 = Threshold.stand_at(gm.player, base_y, ws.x * 0.5)
	gm.player.velocity = Vector2.ZERO
	gm.player.position = thr
	await get_tree().create_timer(0.9).timeout
	_mark("zona0_no_vuelve", gm.world.zone_name == zone0)

	# viajar al segundo bosque (zona 1) y comprobar que ahi SI se vuelve
	gm._travel_next()
	await get_tree().create_timer(2.2).timeout
	var zona1: String = gm.world.zone_name
	_mark("viajo_a_zona1", zona1 != zone0)

	var ws2: Vector2 = gm.world.world_size
	var thr2: Vector2 = Threshold.stand_at(gm.player, ws2.y - 11.0, ws2.x * 0.5)
	gm.player.velocity = Vector2.ZERO
	gm.player.position = thr2
	await get_tree().create_timer(0.9).timeout
	_mark("zona1_vuelve", gm.world.zone_name == zone0)

	print("return_portal_smoke: %d PASS / %d FAIL" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _mark(name: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: " + name)
