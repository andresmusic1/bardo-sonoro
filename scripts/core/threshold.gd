class_name Threshold
extends RefCounted
## Utileria de ALINEACION DE PIES (ronda 35).
##
## El criterio para abrir una puerta ya no es "el circulo de colision toco el
## area", sino "los PIES dibujados del bardo quedan sobre la base (umbral) de
## la puerta, dentro de +/- Threshold.TOL pixeles y dentro del ancho del vano".
## Asi hay que llegar y quedarse parado frente a la puerta, como en la vida.
##
## OJO con la geometria (medida con tests/feet_probe.gd, no supuesta): el PNG
## del bardo mide 108 px de alto, el contenido llena el lienzo (los pies estan
## en la ultima fila), el frame va CENTRADO y con offset (0,-6). Por tanto:
##   - base del sprite dibujado = origen.y + 48   (lo que el jugador VE)
##   - base de la colision      = origen.y - 9    (lo que frena al cuerpo)
## Los dos puntos distan 57 px. El criterio manda sobre los pies dibujados,
## pero los detectores de area tienen que ser lo bastante altos para que la
## colision (que va mas arriba) solape el area: ver ThresholdTrigger.

const TOL := 8.0                 # franja vertical alrededor de la base (px de mundo)
const SPRITE_NAME := "Bardo"     # nombre del nodo del sprite en Player


## Punto de los pies del cuerpo, en coordenadas del mundo.
static func feet_of(body: Node2D) -> Vector2:
	var spr := _sprite_of(body)
	if spr == null:
		return _collision_bottom(body)
	var tex := _frame_texture(spr)
	if tex == null:
		return _collision_bottom(body)
	var h := float(tex.get_height())
	# En Godot 4 no hay SpriteBase2D: cada sprite expone centered/offset propio.
	var centered := true
	var off := Vector2.ZERO
	if spr is AnimatedSprite2D:
		var af: AnimatedSprite2D = spr
		centered = af.centered
		off = af.offset
	elif spr is Sprite2D:
		var s2: Sprite2D = spr
		centered = s2.centered
		off = s2.offset
	var top := (-h * 0.5 if centered else 0.0) + off.y
	return spr.global_position + Vector2(off.x, top + h)


## Base de la colision: respaldo cuando el cuerpo no tiene sprite util.
static func _collision_bottom(body: Node2D) -> Vector2:
	for ch in body.get_children():
		if ch is CollisionShape2D:
			var cs: CollisionShape2D = ch
			var sh: Shape2D = cs.shape
			var bottom := 0.0
			if sh is CircleShape2D:
				bottom = cs.position.y + float((sh as CircleShape2D).radius)
			elif sh is RectangleShape2D:
				bottom = cs.position.y + float((sh as RectangleShape2D).size.y) * 0.5
			elif sh is CapsuleShape2D:
				bottom = cs.position.y + float((sh as CapsuleShape2D).height) * 0.5
			return cs.global_position + Vector2(0.0, bottom)
	return body.global_position


static func _sprite_of(body: Node2D) -> Node:
	var named := body.get_node_or_null(SPRITE_NAME)
	if named != null and (named is Sprite2D or named is AnimatedSprite2D):
		return named
	for ch in body.get_children():
		if ch is Sprite2D or ch is AnimatedSprite2D:
			return ch
	return null


static func _frame_texture(spr: Node) -> Texture2D:
	if spr is AnimatedSprite2D:
		var af: AnimatedSprite2D = spr
		if af.sprite_frames == null:
			return null
		return af.sprite_frames.get_frame_texture(af.animation, af.frame)
	if spr is Sprite2D:
		return (spr as Sprite2D).texture
	return null


## ¿Los pies de `body` estan sobre la base `base_y`, centrados en `center_x`
## y dentro del ancho del vano (`half_width` + holgura lateral)?
static func feet_on_threshold(body: Node2D, base_y: float, center_x: float, half_width: float, side_margin: float = 6.0) -> bool:
	var feet := feet_of(body)
	if absf(feet.y - base_y) > TOL:
		return false
	return absf(feet.x - center_x) <= half_width + side_margin


## Posicion del nodo que deja los PIES sobre `base_y` y centrado en `center_x`.
## La usan los smokes para aparcar al bardo exactamente en el umbral.
static func stand_at(body: Node2D, base_y: float, center_x: float) -> Vector2:
	var feet_off: float = feet_of(body).y - body.position.y
	return Vector2(center_x, base_y - feet_off)