class_name NpcData
extends Resource
## Datos de un bardo NPC que da pistas: nombre visible, frases del dialogo
## (en orden) y color de tunica para su sprite generado por codigo.

@export var display_name: String = ""
@export var lines: Array[String] = []
@export var robe_color: Color = Color(0.6, 0.4, 0.2)
