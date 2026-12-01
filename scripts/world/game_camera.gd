class_name GameCamera
extends Camera2D
## Camara fija por zona: hace zoom-out justo para que la zona quepa completa
## en la pantalla y se ancla a su centro. Al no seguir al jugador, el fondo,
## los portales y los objetos permanecen quietos en la ventana; solo el bardo
## se mueve sobre ellos. setup() se llama cada vez que cambia la zona.

var _target: Node2D


func setup(target: Node2D, world: WorldMap) -> void:
	_target = target
	var vp := get_viewport_rect().size
	var ws := world.world_size
	# Zoom minimo para ver la zona completa (nunca zoom < 1).
	var z := maxf(1.0, maxf(ws.x / vp.x, ws.y / vp.y))
	zoom = Vector2(z, z)
	var center := ws * 0.5
	var half := vp * z * 0.5
	limit_left = int(center.x - half.x)
	limit_right = int(center.x + half.x)
	limit_top = int(center.y - half.y)
	limit_bottom = int(center.y + half.y)
	position_smoothing_enabled = false
	position = center
	make_current()


func _process(_delta: float) -> void:
	# Camara fija: el mundo no se desplaza, solo camina el bardo.
	pass
