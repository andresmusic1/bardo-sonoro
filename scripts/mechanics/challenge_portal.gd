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
## Halo neon dorado que sigue la silueta de la ilustracion (Ronda 64); se
## enciende con pulso cuando el portal queda completado.
var _glow: Sprite2D = null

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
	var tex: Texture2D
	if challenge != null and challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		tex = load("res://assets/cards/minijuego_ritmos_bn.png") if monochrome \
			else load("res://assets/cards/minijuego_ritmos.png")
	else:
		tex = load("res://assets/cards/minijuego_escala.png")
	# Halo neon dorado DETRAS (Ronda 64): copia de la ilustracion, un pelo mas
	# grande, con blend aditivo. Como la ilustracion frontal es opaca, solo se
	# ve el borde dorado -> contorno que sigue la silueta. Empieza apagado.
	var glow := Sprite2D.new()
	glow.name = "PortalGlow"
	glow.texture = tex
	glow.scale = Vector2(0.0766, 0.0766) * 1.30
	glow.modulate = Color(1.0, 0.84, 0.28, 0.55)
	var gmat := CanvasItemMaterial.new()
	gmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = gmat
	glow.visible = false
	add_child(glow)
	_glow = glow
	var art := Sprite2D.new()
	art.name = "PortalArt"
	art.texture = tex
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


## Marca el portal como completado: enciende el neon dorado (pulso de
## respiracion) y, si `pulse`, hace el rebote de celebracion. Se llama al
## resolver en sesion (activate) y al cargar zonas ya resueltas (sin pulso).
func set_completed(pulse: bool = true) -> void:
	activated = true
	queue_redraw()
	if _glow != null:
		_glow.visible = true
		var pulse_tw := create_tween().set_loops()
		pulse_tw.tween_property(_glow, "modulate:a", 0.95, 0.85)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse_tw.tween_property(_glow, "modulate:a", 0.40, 0.85)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if pulse:
		var tw := create_tween()
		scale = Vector2(1.4, 1.4)
		tw.tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)


## Marca el portal como resuelto (con pulso de celebracion).
func activate() -> void:
	set_completed(true)


## La puerta oculta se materializa: dorada, con pulsion de revelado.
func reveal_door() -> void:
	locked_hidden = false
	visible = true
	queue_redraw()
	var tw := create_tween()
	scale = Vector2.ZERO
	tw.tween_property(self, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK)


func _draw() -> void:
	# Ronda 61: por pedido del usuario se quitaron TODOS los anillos de color
	# que rodean los portales de minijuego (circulo relleno + arco + doble
	# anillo del boss). La ilustracion (PortalArt) queda sola. El estado
	# resuelto/no sigue existiendo en codigo (activate/activated), solo no
	# se pinta.
	pass
