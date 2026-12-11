class_name VirtualKeyboard
extends Control
## Piano de una octava (Do4..Do5 por defecto) construido por codigo.
## Clic con el raton o teclado fisico (fila A W S E D F T G Y H J K L).
## Cada tecla suena al instante y emite note_pressed para el controlador.

signal note_pressed(note_name: String)

## Mapa pedagogico tipo piano: cada tecla fisica es un semitono consecutivo
## desde low_midi (A=low, W=low+1, S=low+2, ... P=low+14). GameMain fija el
## rango con set_range() segun las notas del reto, asi el teclado siempre
## muestra la escalera completa (p. ej. Sol4..Sol5 en la "Escala de Sol mayor").
const KEY_MAP: Dictionary = {
	KEY_A: 0, KEY_W: 1, KEY_S: 2, KEY_E: 3, KEY_D: 4, KEY_F: 5,
	KEY_T: 6, KEY_G: 7, KEY_Y: 8, KEY_H: 9, KEY_J: 10, KEY_K: 11,
	KEY_L: 12, KEY_O: 13, KEY_P: 14,
}

@export var note_player: NoteAudioPlayer
@export var low_midi: int = 60      # Do4
var prefer_flats := false  # en retos con bemoles (Fa mayor) rotula el 10mo semitono como Sib en vez de La#
@export var key_count: int = 13     # 13 = una octava Do..Do

var _buttons: Dictionary = {}       # nombre de nota -> Button
var _key_styles: Dictionary = {}    # nombre de nota -> StyleBoxFlat (para el flash)
var _row: HBoxContainer

## Paleta piano: naturales blancas con texto oscuro, sostenidas negras con texto claro.
const KEY_NAT_BG := Color(0.94, 0.93, 0.88)
const KEY_NAT_BORDER := Color(0.42, 0.42, 0.48)
const KEY_NAT_FONT := Color(0.10, 0.11, 0.16)
const KEY_SHARP_BG := Color(0.07, 0.07, 0.10)
const KEY_SHARP_BORDER := Color(0.60, 0.60, 0.68)
const KEY_SHARP_FONT := Color(0.97, 0.97, 1.0)
const KEY_FLASH := Color(0.98, 0.78, 0.25)


func _ready() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.alignment = HBoxContainer.ALIGNMENT_CENTER
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_build_keys()


## Reajusta el rango visible segun el reto (p. ej. Sol4..Sol5 para la
## "Escala de Sol mayor"). GameMain lo llama al abrir cada reto para que
## nunca falte una nota.
func set_range(low: int, count: int, flats: bool = false) -> void:
	count = clampi(count, 1, KEY_MAP.size())
	if low == low_midi and count == key_count and flats == prefer_flats:
		return
	low_midi = low
	key_count = count
	prefer_flats = flats
	_buttons.clear()
	for child in _row.get_children():
		child.queue_free()
	_build_keys()


## Etiqueta de la tecla para un numero midi. En retos con bemol (Fa mayor)
## el 10mo semitono se rotula Sib en vez de La#, para calzar con la
## partitura. El controlador compara por semitono, asi que el nombre no
## cambia la logica del reto.
func _label_for(midi: int) -> String:
	if prefer_flats and midi % 12 == 10:
		return "Sib%d" % (int((midi + 1) / 12) - 1)
	return NoteData.from_midi(midi)


func _build_keys() -> void:
	for i in key_count:
		var midi := low_midi + i
		var note_name := _label_for(midi)
		var btn := Button.new()
		btn.name = note_name
		btn.text = note_name
		btn.focus_mode = Control.FOCUS_NONE   # Space debe quedar libre para el tap
		btn.custom_minimum_size = Vector2(78, 150)
		btn.pressed.connect(_press.bind(note_name, midi))
		var natural := midi % 12 in [0, 2, 4, 5, 7, 9, 11]
		if not natural:
			btn.custom_minimum_size = Vector2(64, 120)
		_apply_key_style(btn, note_name, natural)
		_row.add_child(btn)
		_buttons[note_name] = btn


## Pinta la tecla como tecla real de piano: blanca (natural) o negra (sostenida),
## con borde visible y texto de alto contraste sobre su propio fondo.
func _apply_key_style(btn: Button, note_name: String, natural: bool) -> void:
	var bg: Color = KEY_NAT_BG if natural else KEY_SHARP_BG
	var border: Color = KEY_NAT_BORDER if natural else KEY_SHARP_BORDER
	var font: Color = KEY_NAT_FONT if natural else KEY_SHARP_FONT
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	_key_styles[note_name] = sb
	var hover: StyleBoxFlat = sb.duplicate()
	hover.bg_color = bg.lerp(KEY_FLASH, 0.35)
	var pressed: StyleBoxFlat = sb.duplicate()
	pressed.bg_color = KEY_FLASH
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed"]:
		btn.add_theme_color_override("font_color" if state == "normal" else "font_%s_color" % state, font)


## Pulsa una tecla: sonido inmediato + senal para el controlador.
func _press(note_name: String, midi: int) -> void:
	if note_player != null:
		note_player.play_midi(midi)
	_flash(note_name)
	note_pressed.emit(note_name)


## Ilumina brevemente una tecla (previsualizacion o acierto del jugador).
func flash_note(note_name: String) -> void:
	if _buttons.has(note_name):
		_flash(note_name)


func _flash(note_name: String) -> void:
	var btn: Button = _buttons[note_name]
	var natural := _is_natural(note_name)
	var base_bg: Color = KEY_NAT_BG if natural else KEY_SHARP_BG
	var sb: StyleBoxFlat = _key_styles.get(note_name)
	if sb == null:
		return
	var tw := create_tween()
	tw.tween_property(sb, "bg_color", KEY_FLASH, 0.08)
	tw.tween_property(sb, "bg_color", base_bg, 0.3)


func _is_natural(note_name: String) -> bool:
	var midi := NoteData.to_midi(note_name)
	return midi >= 0 and midi % 12 in [0, 2, 4, 5, 7, 9, 11]


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return  # en el mapa, WASD es movimiento, no teclas de piano
	if event is InputEventKey and event.pressed and not event.echo:
		var offset: Variant = KEY_MAP.get(event.physical_keycode)
		if offset != null and int(offset) < key_count:
			var midi := low_midi + int(offset)
			_press(_label_for(midi), midi)
			accept_event()
