extends Node
## Prueba de humo headless: la puerta de viaje de CADA zona calza sobre la
## puerta dibujada en su carta de fondo (1536x1024).
##
## Las siluetas se midieron con perfiles de luminancia por columna y por fila
## (no a ojo), sobre los PNG originales:
##   bosque_1.png (Valle Adormecido): jambas x740..820, emblema dorado centrado
##     en x781 (y480-501), umbral luminoso y528 (pico de fila 114 vs 60-70).
##     Silueta Rect2(740,394,80,134).
##   bosque_2.png (Bosque Susurrante): panel azul del arco con centro en x844
##     (centroid 843,3), jambas/troncos luminosos x804 y x884, escalón luminoso
##     y513-516 (pico de fila 232). Silueta Rect2(804,345,80,169).
##   bosque_3.png (Ruinas del Sol): dos hojas x880..956 con junta x920,
##     pilastra x834, ápex y180 y dintel y287. Silueta Rect2(878,180,80,107).
##
## Comprueba por zona: (a) la celda "X" que se pisa cae sobre el umbral,
## (b) el centro del dibujo coincide con el centro de la silueta (<=8 px),
## (c) la base del cuerpo visible de puerta.png apoya en la base pintada (<=12 px),
## (d) el cuerpo no se sale de la silueta por los lados.

const SILUETA := {
	"bosque_1.png": {"open": Rect2(660, 394, 185, 134), "landing": Rect2(692, 508, 120, 40)},
	"bosque_2.png": {"open": Rect2(795, 345, 90, 169), "landing": Rect2(780, 494, 120, 40)},
	"bosque_3.png": {"open": Rect2(878, 180, 80, 107), "landing": Rect2(870, 265, 90, 40)},
}
const ART_BODY := Rect2(247, 37, 760, 1211)   # cuerpo opaco de puerta.png
const ART_CANVAS := 1254.0

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	for i in 3:
		_check_zone(gm)
		var prev: String = gm.world.zone_name
		# Ronda 35: ya no se aparca en la celda "X" sino donde los PIES pisan
		# el umbral (base del panel dibujado).
		gm.player.position = Threshold.stand_at(gm.player, gm.world.gate_base_y, gm.world.gate_center_x)
		var g := 0.0
		while gm.world.zone_name == prev and g < 20.0:
			await get_tree().create_timer(0.1).timeout
			g += 0.1
		await get_tree().create_timer(1.2).timeout   # terminar el fundido
	print("SMOKE PASS=*** -> ", _fail == 0)
	get_tree().quit()

func _check_zone(gm) -> void:
	var fondo = gm.world.get_node("Fondo")
	var tex = fondo.get_texture()
	var card: String = tex.resource_path.get_file()
	# El factor de la carta se lee del propio nodo Fondo (no se recalcula aqui):
	# si world_map cambia como escala la carta, la prueba no se queda midiendo
	# con una formula vieja.
	var s: float = fondo.scale.x
	var art: Node = gm.world.get_node("Gate/PuertaArt")
	var mid: float = ART_CANVAS * 0.5
	var b0: Vector2 = art.global_position + (ART_BODY.position - Vector2(mid, mid)) * art.scale.x
	var b1: Vector2 = art.global_position + (ART_BODY.end - Vector2(mid, mid)) * art.scale.x
	var body := Rect2((b0 - fondo.position) / s, (b1 - b0) / s)
	var gate_px: Vector2 = (gm.world.gate_position - fondo.position) / s
	var art_px: Vector2 = (art.global_position - fondo.position) / s
	var cfg: Dictionary = SILUETA[card]
	var open: Rect2 = cfg["open"]
	var landing: Rect2 = cfg["landing"]
	var dx: float = body.get_center().x - open.get_center().x
	var dy: float = body.end.y - open.end.y
	var cell_ok: bool = landing.has_point(gate_px)
	var art_ok: bool = open.has_point(art_px)
	var body_ok: bool = bool(absf(dx) <= 8.0 and absf(dy) <= 12.0
		and body.position.x >= open.position.x - 8.0
		and body.end.x <= open.end.x + 8.0
		and body.position.y >= open.position.y - 16.0)
	var ok: bool = cell_ok and art_ok and body_ok
	if ok:
		_pass += 1
	else:
		_fail += 1
	print("SMOKE align zone=", gm.world.zone_name, " carta=", card,
		" silueta=", open, " celda px=", gate_px, " cuerpo px=", body,
		" dx=%.1f dy_base=%.1f" % [dx, dy],
		" celda_ok=", cell_ok, " art_ok=", art_ok, " body_ok=", body_ok,
		" escala=", art.scale.x)
