class_name LogrosOverlay
extends Control
## Panel de logros «Ecos del Ritmo»: las 13 insignias (apertura, hitos por
## cantidad, bosque y maestra) con su estado conseguido/bloqueado. Se abre
## desde el menu de pausa; ESC lo cierra. Solo por codigo.

signal closed

var _rows_box: VBoxContainer
var _count_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.06, 0.88)
	add_child(dim)
	var box := VBoxContainer.new()
	box.name = "Caja"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(780, 0)
	box.position = Vector2(-390, -300)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.name = "Titulo"
	title.text = "🏆 Logos del Ritmo 🏆"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	_count_label = Label.new()
	_count_label.name = "Recuento"
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	_count_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_count_label)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.custom_minimum_size = Vector2(780, 420)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "Filas"
	_rows_box.add_theme_constant_override("separation", 6)
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows_box)
	box.add_child(scroll)
	var close_btn := Button.new()
	close_btn.name = "Cerrar"
	close_btn.text = "Cerrar (ESC)"
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close)
	box.add_child(close_btn)
	hide()


## Llena las filas con los 13 logros. `desbloqueados` = ids conseguidos;
## `forest_names` = nombre de cada bosque (descripcion de su insignia).
func build(desbloqueados: Array, forest_names: Array) -> void:
	for c in _rows_box.get_children():
		c.queue_free()
	var lista := Logros.listar(0, desbloqueados, forest_names)
	var conseguidos := 0
	for item in lista:
		var ok := bool(item.conseguido)
		if ok:
			conseguidos += 1
		var row := HBoxContainer.new()
		row.name = "Fila_%s" % item.id
		row.add_theme_constant_override("separation", 12)
		var icon := Label.new()
		icon.text = "🏆" if ok else "·"
		icon.custom_minimum_size = Vector2(30, 0)
		icon.add_theme_color_override("font_color",
			Color(0.95, 0.85, 0.5) if ok else Color(0.45, 0.48, 0.6))
		row.add_child(icon)
		var name_lbl := Label.new()
		name_lbl.text = String(item.nombre)
		name_lbl.custom_minimum_size = Vector2(230, 0)
		name_lbl.add_theme_color_override("font_color",
			Color(0.95, 0.85, 0.5) if ok else Color(0.45, 0.48, 0.6))
		row.add_child(name_lbl)
		var cat_lbl := Label.new()
		cat_lbl.text = String(item.categoria)
		cat_lbl.custom_minimum_size = Vector2(95, 0)
		cat_lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))
		row.add_child(cat_lbl)
		var desc_lbl := Label.new()
		desc_lbl.text = String(item.desc)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.add_theme_color_override("font_color",
			Color(0.6, 0.9, 0.85) if ok else Color(0.45, 0.48, 0.6))
		row.add_child(desc_lbl)
		var estado := Label.new()
		estado.text = "conseguido" if ok else "bloqueado"
		estado.custom_minimum_size = Vector2(95, 0)
		estado.add_theme_color_override("font_color",
			Color(0.5, 0.9, 0.8) if ok else Color(0.45, 0.48, 0.6))
		row.add_child(estado)
		_rows_box.add_child(row)
	_count_label.text = "%d de %d logros conseguidos — se acumulan al resolver ritmos random" % [conseguidos, lista.size()]


func open() -> void:
	show()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
