class_name ChallengePortal
extends Area2D
## Portal del valle adormecido: al tocarlo con el bardo, abre el reto
## musical asignado (`challenge`). Al resolverlo queda "despierto" (verde)
## y deja de molestar. El dibujo es procedural hasta tener arte.

signal entered(portal: ChallengePortal)

@export var challenge: SpellChallengeData

var activated := false
var master_door := false    # puerta oculta del Tempo Perfecto (dorado, blanceta)
var locked_hidden := false  # invisible e inactiva hasta cumplir la condicion


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 26.0
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if activated or challenge == null or locked_hidden:
		return
	if body is Player:
		entered.emit(self)


## Marca el portal como resuelto.
func activate() -> void:
	activated = true
	queue_redraw()
	# Pulso de celebracion.
	var tw := create_tween()
	scale = Vector2(1.4, 1.4)
	tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)


## La puerta oculta se materializa: dorada, con pulsion de revelado.
func reveal_door() -> void:
	locked_hidden = false
	visible = true
	queue_redraw()
	var tw := create_tween()
	scale = Vector2.ZERO
	tw.tween_property(self, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK)


func _draw() -> void:
	var is_boss := challenge != null and challenge.boss
	var awake := Color(0.45, 0.9, 0.55)
	# Color UNIFICADO para todo minijuego de ritmo en todos los bosques
	# (morado del duelo): el jugador asocia anillo morado = ritmo. Los
	# retos de notas mantienen el azul; el doble anillo sigue marcando al
	# Bardo Oscuro y la puerta del Tempo su dorado propio.
	var is_rhythm := challenge != null and challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM
	var normal := Color(0.75, 0.38, 0.9) if is_rhythm else Color(0.4, 0.75, 1.0)
	var col := awake if activated else normal
	if master_door:
		col = Color(0.95, 0.8, 0.35)  # dorado: no es un portal comun
	draw_circle(Vector2.ZERO, 26.0, Color(col.r, col.g, col.b, 0.18))
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 40, col, 4.0)
	if is_boss and not activated:
		# Doble anillo: el portal del Bardo Oscuro se nota a la legua.
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.65), 2.0)
	if master_door:
		# Puerta del Tempo: blanceta (♩ abierta = redonda) dorada, circulo
		# hueco en lugar de la negra con plica.
		draw_circle(Vector2(0, 1), 9.5, Color(0.95, 0.8, 0.35, 0.95))
		draw_circle(Vector2(0, 1), 5.0, Color(0.04, 0.05, 0.08, 0.92))
		return
	# Figura ritmica "negra" (♩): cabeza eliptica inclinada + plica unida a ella.
	var glyph := Color(col.r, col.g, col.b, 0.95)
	var head_center := Vector2(-1.5, 5.0)
	var pts: PackedVector2Array = []
	for k in 24:
		var ang := TAU * float(k) / 24.0
		var p := Vector2(cos(ang) * 6.8, sin(ang) * 4.8)
		p = p.rotated(-0.35) + head_center
		pts.append(p)
	draw_polygon(pts, PackedColorArray([glyph]))
	# Plica (palo de la negra): nace dentro de la cabeza y sube hasta -15.
	draw_rect(Rect2(Vector2(4.2, -15.0), Vector2(2.4, 21.0)), glyph)
