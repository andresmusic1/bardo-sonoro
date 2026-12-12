class_name ChallengePortal
extends ThresholdTrigger
## Portal del valle adormecido: al tocarlo con el bardo, abre el reto
## musical asignado (`challenge`). La ilustracion de ingreso es la imagen
## PNG del minijuego (ritmos/escala segun tipo); el anillo de color queda
## como estado. Al resolverlo queda "despierto" (verde); aun asi puede
## re-ingresarse al minijuego cuando se quiera, resuelto o no.
##
## Ronda 35: el disparo ya no es "el circulo toco el area", sino alineacion de
## pies (Threshold): el bardo abre el portal cuando sus pies dibujados quedan
## sobre la base de la ilustracion (48 px por debajo del centro de la celda),
## dentro de +/- Threshold.TOL px y del ancho del dibujo.

signal entered(portal: ChallengePortal)

@export var challenge: SpellChallengeData
## Clave estable del slot procedural ("bosque_minijuego"); "" en melódicos y
## bonus. La usa game_main para rastrear lo resuelto por nivel.
var proc_key: String = ""
## Ilustración en blanco y negro (bonus del bosque 6).
var monochrome: bool = false
## El portal abre la galeria BONUS de ritmos clasicos (no un reto unico):
## game_main intercepta y abre el repertorio filtrado a los ritmos.
var bonus_gallery: bool = false

var activated := false
var master_door := false    # puerta oculta del Tempo Perfecto (dorado, blanceta)
var locked_hidden := false  # invisible e inactiva hasta cumplir la condicion

## Base (umbral) de la ilustracion del portal, en px locales del nodo: el PNG
## de 1254 px se dibuja a 0.0766 -> 96 px de alto, centrado en la celda.
const ART_H := 96.05
const ART_HALF := ART_H * 0.5
## Holgura lateral del vano (px de mundo).
const SIDE_MARGIN := 6.0


func _ready() -> void:
	# Detector de cercania: un rectangulo que cubre desde bien por encima de la
	# base hasta poco por debajo de ella. Tiene que ser ALTO porque la colision
	# del bardo va ~57 px por encima de sus pies dibujados (ver Threshold); si
	# el area fuera solo la franja del umbral, el cuerpo nunca la solaparia.
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	# Detector de cercania: de ART_H px por encima de la base hasta 16 px por
	# debajo. Es ALTO a proposito: la colision del bardo va ~57 px por encima de
	# sus pies dibujados (ver Threshold), asi que si el area fuera solo la franja
	# del umbral el cuerpo nunca la solaparia y el portal jamas abriria.
	var top := ART_HALF - ART_H
	var bot := ART_HALF + 16.0
	shape.size = Vector2(ART_H + SIDE_MARGIN * 2.0, bot - top)
	cs.shape = shape
	cs.position = Vector2(0.0, (top + bot) * 0.5)
	add_child(cs)
	configure(global_position.y + ART_HALF, global_position.x, ART_HALF, SIDE_MARGIN)
	triggered.connect(_on_threshold)

	# Ilustracion de ingreso: imagen PNG del minijuego (ritmos/escala segun
	# el tipo de reto), vista a 96 px de alto y centrada en la celda.
	var art := Sprite2D.new()
	art.name = "PortalArt"
	if challenge != null and challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		art.texture = load("res://assets/cards/minijuego_ritmos_bn.png") if monochrome \
			else load("res://assets/cards/minijuego_ritmos.png")
	else:
		art.texture = load("res://assets/cards/minijuego_escala.png")
	art.scale = Vector2(0.0766, 0.0766)  # 1254 px de alto -> 96 px
	add_child(art)


## El bardo se quedo parado con los pies sobre la base del portal.
## El portal puede re-abrirse las veces que haga falta, Resuelto o no (lo
## decide el rearme por flanco de ThresholdTrigger: al salir de la base y
## volver a pisarla se dispara otra vez).
func _on_threshold(_body: Node2D) -> void:
	if challenge == null or locked_hidden:
		return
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
