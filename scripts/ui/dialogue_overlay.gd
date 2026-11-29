class_name DialogueOverlay
extends Control
## Caja de dialogo estilo visual novel (solo por codigo): panel inferior con
## nombre del NPC y texto con maquina de escribir. ENTER/ESPACIO avanza; al
## terminar emite `finished`. while_open bloquea al jugador.

signal finished

const CHARS_PER_SEC := 42.0
const PAD := 22.0

var _npc_lines: Array[String] = []
var _npc_name := ""
var _index := 0
var _typed := 0.0
var _full: String = ""
var _open := false

var _name_label: Label
var _text_label: Label
var _hint_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	var panel := Panel.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 140.0
	panel.offset_right = -140.0
	panel.offset_top = -190.0
	panel.offset_bottom = -46.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.07, 0.12, 0.95)
	st.border_color = Color(0.6, 0.52, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	st.content_margin_left = PAD
	st.content_margin_right = PAD
	st.content_margin_top = 12.0
	st.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", st)
	add_child(panel)

	_name_label = Label.new()
	_name_label.name = "Nombre"
	_name_label.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	_name_label.add_theme_font_size_override("font_size", 17)
	_name_label.position = Vector2(PAD, 8)
	panel.add_child(_name_label)

	_text_label = Label.new()
	_text_label.name = "Texto"
	_text_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	_text_label.add_theme_font_size_override("font_size", 15)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_text_label.offset_left = PAD
	_text_label.offset_right = -PAD
	_text_label.offset_top = 38.0
	_text_label.offset_bottom = -30.0
	panel.add_child(_text_label)

	_hint_label = Label.new()
	_hint_label.name = "PistaAvance"
	_hint_label.text = "ENTER continuar ▸"
	_hint_label.add_theme_color_override("font_color", Color(0.6, 0.62, 0.72))
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint_label.offset_left = -170.0
	_hint_label.offset_top = -24.0
	panel.add_child(_hint_label)


func is_open() -> bool:
	return _open


## Inicia el dialogo completo del NPC.
func open(data: NpcData) -> void:
	if data == null or data.lines.is_empty():
		return
	_npc_lines = data.lines
	_npc_name = data.display_name
	_index = 0
	_open = true
	visible = true
	_show_current()


## ENTER/ESPACIO: revela la frase entera o pasa a la siguiente.
## Devuelve true si el dialogo seguia abierto (para consumir el input).
func advance() -> bool:
	if not _open:
		return false
	if _typed < _full.length():
		_typed = float(_full.length())   # revelar todo
	else:
		_index += 1
		if _index >= _npc_lines.size():
			_close()
			return true
		_show_current()
	return true


func _show_current() -> void:
	_full = _npc_lines[_index]
	_typed = 0.0
	if _npc_name != "":
		_name_label.text = "« %s »" % _npc_name
	else:
		_name_label.text = ""
	_text_label.text = ""


func _process(delta: float) -> void:
	if not _open:
		return
	if _typed < _full.length():
		_typed += delta * CHARS_PER_SEC
		var n: int = mini(int(_typed), _full.length())
		_text_label.text = _full.substr(0, n)
		_hint_label.visible = false
	else:
		_hint_label.visible = true
		if _index + 1 >= _npc_lines.size():
			_hint_label.text = "ENTER cerrar ✕"
		else:
			_hint_label.text = "ENTER continuar ▸"


func _close() -> void:
	_open = false
	visible = false
	finished.emit()


## Cierra el dialogo de golpe (ESC).
func close() -> void:
	if _open:
		_close()
