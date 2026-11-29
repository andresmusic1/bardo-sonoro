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
	draw_circle(Vector2.ZERO, 7.0, col)
	# Minima "nota musical" como glifo del portal.
	draw_rect(Rect2(Vector2(9.0, -16.0), Vector2(2.5, 18.0)), Color(col.r, col.g, col.b, 0.8))
	draw_circle(Vector2(9.5, 2.5), 4.5, Color(col.r, col.g, col.b, 0.8))
