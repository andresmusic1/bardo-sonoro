class_name GameCamera
extends Camera2D
## Camara del bardo: sigue al jugador con suavizado y se recorta a los
## bordes de la zona. Si la zona es mas pequena que la pantalla, la centra.
## Llama setup() cada vez que cambia la zona (lo hace GameMain).

var _target: Node2D


func setup(target: Node2D, world: WorldMap) -> void:
	_target = target
	var vp := get_viewport_rect().size
	var ws := world.world_size
	if ws.x > vp.x:
		limit_left = 0
		limit_right = int(ws.x)
	else:
		# Zona estrecha: unico centro posible = centro del mundo.
		limit_left = int(ws.x * 0.5 - vp.x * 0.5) - 1
		limit_right = int(ws.x * 0.5 + vp.x * 0.5) + 1
	if ws.y > vp.y:
		limit_top = 0
		limit_bottom = int(ws.y)
	else:
		limit_top = int(ws.y * 0.5 - vp.y * 0.5) - 1
		limit_bottom = int(ws.y * 0.5 + vp.y * 0.5) + 1

	position_smoothing_enabled = true
	position_smoothing_speed = 6.0
	position = target.position
	reset_smoothing()
	make_current()


func _process(_delta: float) -> void:
	if _target != null:
		global_position = _target.global_position
