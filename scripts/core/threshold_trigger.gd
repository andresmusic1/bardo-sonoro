class_name ThresholdTrigger
extends Area2D
## Area2D que dispara por ALINEACION DE PIES (ver Threshold).
##
## El area funciona solo como DETECTOR DE CERCANIA: la condicion real la pone
## Threshold.feet_on_threshold (los pies dibujados del bardo sobre la base de
## la puerta, +/- Threshold.TOL px y dentro del ancho del vano). Por eso el
## Area2D debe ser mas alto que la franja: la colision del bardo va ~57 px por
## ENCIMA de sus pies dibujados y si el area fuera solo la franja, el cuerpo
## nunca la solaparia y la puerta jamas se abriria.
##
## Tras disparar queda en latch (`_fired`) hasta que el jugador sale de la base
## (rearme por flanco automatico) o se llame a rearm() explicitamente.

signal triggered(body: Node2D)

## y de la base (umbral) de la puerta, en coordenadas del mundo.
var base_y := 0.0
## Centro horizontal del vano (px de mundo).
var center_x := 0.0
## Media anchura del vano (px de mundo).
var half_width := 40.0
## Holgura lateral extra (px de mundo).
var side_margin := 6.0
## Interruptor externo: en false el area ignora a todos los cuerpos.
var armed := true

var _fired := false


## Configura la linea del umbral. `p_base_y`/`p_center_x` en coordenadas del
## mundo; `p_half_width` es la media anchura del vano de la puerta.
func configure(p_base_y: float, p_center_x: float, p_half_width: float, p_margin: float = 6.0) -> void:
	base_y = p_base_y
	center_x = p_center_x
	half_width = p_half_width
	side_margin = p_margin
	rearm()


## Permite volver a disparar (p.ej. al cerrar un reto sobre el mismo portal).
func rearm() -> void:
	_fired = false


func _physics_process(_delta: float) -> void:
	if not armed:
		return
	var inside := false
	for body in get_overlapping_bodies():
		if not (body is Player):
			continue
		if Threshold.feet_on_threshold(body, base_y, center_x, half_width, side_margin):
			inside = true
			if not _fired:
				_fired = true
				triggered.emit(body)
			break
	# Rearme por flanco: al SALIR de la base el disparo queda libre de nuevo, asi
	# el portal puede volver a abrirse cuando el jugador regrese (aun si el reto
	# ya estaba resuelto). Mientras siga pisando la base no se re-dispara, lo que
	# evita bucles al cerrar un reto sin haberse movido del portal.
	if not inside:
		_fired = false