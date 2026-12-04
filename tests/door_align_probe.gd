extends Node
## Probe de calce: renderiza Ruinas del Sol con la config REAL de la zona (.tres),
## traduce el cuerpo visible de puerta.png a pixeles de la ilustracion de fondo,
## imprime el descentraje numerico y guarda una captura con guias. Decide con
## pixeles, no a ojo. No escribe la partida real.
## Correr en modo ventana: en headless get_viewport().get_texture() devuelve null.

## Siluetas medidas sobre los PNG originales (1536x1024) con perfiles de
## luminancia por columna y por fila, no a ojo:
##  bosque_3.png (Ruinas): pilastra dorada x834, hoja izquierda x880, junta de
##    las dos hojas x920 (pico), hoja derecha x956, apice y180, dintel luminoso
##    y270-287. Marco dorado x834-980.
##  bosque_1.png (Valle): jambas x740..820, emblema dorado (clave de sol)
##    centroid (781, 491), umbral/escalones luminosos y528 (pico de fila 114
##    contra 60-70) y y548-550. Arco de piedra: apice ~y394.
##  bosque_2.png (Bosque Susurrante): arco organico de ramas; panel azul con
##    centroid x843, troncos-jambas luminosos x804 y x884 (min interior
##    x834-854), escalon luminoso y513-516 (pico de fila 232 contra ~100).
##    Apice del arco ~y345.
const SILUETAS := {
	"bosque_3.png": {"open": Rect2(878, 180, 80, 107), "frame": Rect2(834, 140, 146, 190)},
	"bosque_1.png": {"open": Rect2(660, 394, 185, 134), "frame": Rect2(620, 350, 260, 195)},
	"bosque_2.png": {"open": Rect2(795, 345, 90, 169), "frame": Rect2(770, 320, 160, 200)},
}
var DOOR_OPEN := Rect2(878, 180, 80, 107)    # se resuelve segun la carta cargada
var DOOR_FRAME := Rect2(834, 140, 146, 190)
## Cuerpo visible de assets/cards/puerta.png (alpha>60) dentro del lienzo 1254.
const ART_BODY := Rect2(247, 37, 760, 1211)
const ART_CANVAS := 1254.0

var gm: Node


func _ready() -> void:
	SaveSystem.enabled = false
	gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().create_timer(1.2).timeout
	var zidx: int = 1
	var env: String = OS.get_environment("PROBE_ZONE")
	if env.is_valid_int():
		zidx = env.to_int()
	gm.call("_load_zone", zidx)
	await get_tree().create_timer(1.5).timeout

	var world: Node = gm.world
	var fondo: Node = world.get_node("Fondo")
	var cfg: Dictionary = SILUETAS[fondo.get_texture().resource_path.get_file()]
	DOOR_OPEN = cfg["open"]
	DOOR_FRAME = cfg["frame"]
	var s: float = fondo.scale.x
	var bgpos: Vector2 = fondo.position
	var art: Node = world.get_node("Gate/PuertaArt")
	print("PROBE zone=", world.zone_name, " world=", world.world_size,
		" bg scale=", s, " bg pos=", bgpos)
	print("PROBE gate=", world.gate_position, " escala=", art.scale.x,
		" offset=", art.position)

	var body: Rect2 = _body_illustration(art, bgpos, s)
	var oc: Vector2 = DOOR_OPEN.get_center()
	print("PROBE cuerpo ilustracion x %.1f..%.1f y %.1f..%.1f ancho %.1f alto %.1f"
		% [body.position.x, body.end.x, body.position.y, body.end.y,
			body.size.x, body.size.y])
	print("PROBE silueta ilustracion x %.1f..%.1f y %.1f..%.1f centro (%.1f, %.1f)"
		% [DOOR_OPEN.position.x, DOOR_OPEN.end.x, DOOR_OPEN.position.y,
			DOOR_OPEN.end.y, oc.x, oc.y])
	print("PROBE descentraje dx=%.1f dy_base=%.1f cubrimiento_ancho=%.2f holgura_izq=%.1f holgura_der=%.1f holgura_arriba=%.1f"
		% [body.get_center().x - oc.x, body.end.y - DOOR_OPEN.end.y,
			body.size.x / DOOR_OPEN.size.x,
			DOOR_OPEN.position.x - body.position.x,
			body.end.x - DOOR_OPEN.end.x,
			body.position.y - DOOR_OPEN.position.y])

	var gate: Node = world.get_node("Gate")
	var shape: Node = gate.get_child(0)
	var half: Vector2 = (shape.shape as RectangleShape2D).size * 0.5
	_print_world_box("area de disparo", Rect2(gate.position - half, half * 2.0), bgpos, s)

	# Guia visual: silueta y marco dibujados, proyectados al mundo.
	var guide := Node2D.new()
	guide.name = "Guia"
	gate.get_parent().add_child(guide)
	_outline(guide, DOOR_OPEN, Color(1, 0.1, 0.1, 0.9), 2.0, bgpos, s)
	_outline(guide, DOOR_FRAME, Color(0.1, 0.9, 1.0, 0.7), 1.0, bgpos, s)
	await get_tree().create_timer(0.4).timeout
	_capture("door_align_actual.png")
	get_tree().quit(0)


## Caja del cuerpo visible (no el lienzo transparente) en pixeles de ilustracion.
func _body_illustration(art: Node, bgpos: Vector2, s: float) -> Rect2:
	var mid: float = ART_CANVAS * 0.5
	var c: Vector2 = art.global_position
	var p0: Vector2 = c + (ART_BODY.position - Vector2(mid, mid)) * art.scale.x
	var p1: Vector2 = c + (ART_BODY.end - Vector2(mid, mid)) * art.scale.x
	var i0: Vector2 = (p0 - bgpos) / s
	var i1: Vector2 = (p1 - bgpos) / s
	return Rect2(i0, i1 - i0)


func _print_world_box(label: String, box: Rect2, bgpos: Vector2, s: float) -> void:
	var a: Vector2 = (box.position - bgpos) / s
	var b: Vector2 = (box.end - bgpos) / s
	print("PROBE %s -> ilustracion x %.1f..%.1f y %.1f..%.1f (mundo %s %s)"
		% [label, a.x, b.x, a.y, b.y, box.position, box.end])


func _capture(fname: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://" + fname)
	print("PROBE saved user://", fname)


## Dibuja un rectangulo de la ilustracion en coordenadas de mundo.
func _outline(parent: Node, r: Rect2, col: Color, w: float, bgpos: Vector2, s: float) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([
		_px_to_world(Rect2(r.position.x - 0.5, r.position.y - 0.5, 1, 1), bgpos, s),
		_px_to_world(Rect2(r.end.x - 0.5, r.position.y - 0.5, 1, 1), bgpos, s),
		_px_to_world(Rect2(r.end.x - 0.5, r.end.y - 0.5, 1, 1), bgpos, s),
		_px_to_world(Rect2(r.position.x - 0.5, r.end.y - 0.5, 1, 1), bgpos, s),
		_px_to_world(Rect2(r.position.x - 0.5, r.position.y - 0.5, 1, 1), bgpos, s)])
	line.default_color = col
	line.width = w
	line.z_index = 90
	parent.add_child(line)


func _px_to_world(r: Rect2, bgpos: Vector2, s: float) -> Vector2:
	return bgpos + r.get_center() * s
