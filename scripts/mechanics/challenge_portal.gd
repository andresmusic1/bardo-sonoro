class_name ChallengePortal
extends Area2D
## Portal del valle adormecido: al tocarlo con el bardo, abre el reto
## musical asignado (`challenge`). Al resolverlo queda "despierto" (verde)
## y deja de molestar. El dibujo es procedural hasta tener arte.

signal entered(portal: ChallengePortal)

@export var challenge: SpellChallengeData

var activated := false


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 26.0
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if activated or challenge == null:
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


func _draw() -> void:
	var is_boss := challenge != null and challenge.boss
	var awake := Color(0.45, 0.9, 0.55)
	var normal := Color(0.75, 0.38, 0.9) if is_boss else Color(0.4, 0.75, 1.0)
	var col := awake if activated else normal
	draw_circle(Vector2.ZERO, 26.0, Color(col.r, col.g, col.b, 0.18))
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 40, col, 4.0)
	if is_boss and not activated:
		# Doble anillo: el portal del Bardo Oscuro se nota a la legua.
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 32, Color(col.r, col.g, col.b, 0.65), 2.0)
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
