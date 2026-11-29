class_name VictoryOverlay
extends Control
## Pantalla final: aparece cuando todos los hechizos del mundo (retos unicos
## de las 3 zonas) estan despiertos. Solo texto y fundido (sin assets);
## GameMain decide cuando mostrarla.


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.06, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box := VBoxContainer.new()
	box.name = "Texto"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(680, 0)
	box.position = Vector2(-340, -90)
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := Label.new()
	title.name = "Titulo"
	title.text = "¡EL MUNDO VOLVIO A CANTAR!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	var sub := Label.new()
	sub.name = "Detalle"
	sub.text = "Todos los portales estan despiertos y las canciones del valle,\nlas ruinas y el bosque suenan juntas por primera vez."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
	sub.add_theme_font_size_override("font_size", 18)
	box.add_child(sub)

	var again := Label.new()
	again.name = "Aviso"
	again.text = "Pulsa ENTER para seguir explorando el mundo"
	again.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	again.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))
	again.add_theme_font_size_override("font_size", 16)
	box.add_child(again)

	modulate.a = 0.0
	hide()


func show_victory() -> void:
	show()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.9)


func hide_victory() -> void:
	hide()
	modulate.a = 1.0
