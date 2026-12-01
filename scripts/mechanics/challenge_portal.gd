class_name ChallengePortal
extends Area2D
## Portal del valle adormecido: al tocarlo con el bardo, abre el reto
## musical asignado (`challenge`). La ilustracion de ingreso es la imagen
## PNG del minijuego (ritmos/escala segun tipo); el anillo de color queda
## como estado. Al resolverlo queda "despierto" (verde) y deja de molestar.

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

	# Ilustracion de ingreso: imagen PNG del minijuego (ritmos/escala segun
	# el tipo de reto), vista a 96 px de alto y centrada en la celda.
	var art := Sprite2D.new()
	art.name = "PortalArt"
	if challenge != null and challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		art.texture = load("res://assets/cards/minijuego_ritmos.png")
	else:
		art.texture = load("res://assets/cards/minijuego_escala.png")
	art.scale = Vector2(0.0766, 0.0766)  # 1254 px de alto -> 96 px
	add_child(art)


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
	# La ilustracion (PortalArt, 96 px) ocupa el centro: el anillo de
	# estado rodea la imagen a radio 48; el boss duplica el anillo.
	draw_circle(Vector2.ZERO, 48.0, Color(col.r, col.g, col.b, 0.16))
	draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 64, col, 4.0)
	if is_boss and not activated:
		draw_arc(Vector2.ZERO, 38.0, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.65), 2.0)
