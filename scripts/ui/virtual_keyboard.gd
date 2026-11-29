class_name VirtualKeyboard
extends Control
## Piano de una octava (Do4..Do5 por defecto) construido por codigo.
## Clic con el raton o teclado fisico (fila A W S E D F T G Y H J K L).
## Cada tecla suena al instante y emite note_pressed para el controlador.

signal note_pressed(note_name: String)

## Mapa pedagogico tipo piano: teclas blancas en A S D F G H J y
## sostenidos en W E T Y (aqui hasta La#). O/P amplian a Do#5 y Re5
## para que el teclado cubra todos los retos ( maxima nota = Re5 ).
const KEY_MAP: Dictionary = {
	KEY_A: 0, KEY_W: 1, KEY_S: 2, KEY_E: 3, KEY_D: 4, KEY_F: 5,
	KEY_T: 6, KEY_G: 7, KEY_Y: 8, KEY_H: 9, KEY_J: 10, KEY_K: 11,
	KEY_L: 12, KEY_O: 13, KEY_P: 14,
}

@export var note_player: NoteAudioPlayer
@export var low_midi: int = 60      # Do4
@export var key_count: int = 13     # 13 = una octava Do..Do

var _buttons: Dictionary = {}       # nombre de nota -> Button
var _row: HBoxContainer


func _ready() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 4)
	_row.alignment = HBoxContainer.ALIGNMENT_CENTER
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_row)
	_build_keys()


## Reajusta el rango visible (p. ej. Do4..Re5 para el reto "Escalera de Re").
## GameMain lo llama al abrir cada reto para que nunca falte una nota.
func set_range(low: int, count: int) -> void:
	count = clampi(count, 1, KEY_MAP.size())
	if low == low_midi and count == key_count:
		return
	low_midi = low
	key_count = count
	_buttons.clear()
	for child in _row.get_children():
		child.queue_free()
	_build_keys()


func _build_keys() -> void:
	for i in key_count:
		var midi := low_midi + i
		var note_name := NoteData.from_midi(midi)
		var btn := Button.new()
		btn.name = note_name
		btn.text = note_name
		btn.focus_mode = Control.FOCUS_NONE   # Space debe quedar libre para el tap
		btn.custom_minimum_size = Vector2(78, 150)
		var natural := midi % 12 in [0, 2, 4, 5, 7, 9, 11]
		if natural:
			btn.add_theme_color_override("font_color", Color(0.12, 0.13, 0.2))
		else:
			btn.modulate = Color(0.55, 0.58, 0.75)   # teclas "negras" mas oscuras
			btn.custom_minimum_size = Vector2(64, 120)
		btn.pressed.connect(_press.bind(note_name, midi))
		_row.add_child(btn)
		_buttons[note_name] = btn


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
	var base: Color = Color(0.55, 0.58, 0.75) if not _is_natural(note_name) else Color.WHITE
	btn.modulate = Color(1.0, 0.85, 0.35)
	var tw := create_tween()
	tw.tween_property(btn, "modulate", base, 0.28)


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
			_press(NoteData.from_midi(midi), midi)
			accept_event()
