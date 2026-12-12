class_name RepertoireOverlay
extends Control
## Repertorio del Bardo: todos los retos del registro global, en orden de id.
## Cada hechizo resuelto despierta su cancion del repertorio: las notas suenan
## como progresion (NoteAudioPlayer) y los ritmos como percusion sobre su
## rejilla. El estado "despierto" sale del guardado (ids resueltos), asi que
## partida.cfg NO gana campos nuevos.

signal closed
signal play_requested(data: SpellChallengeData)   # galeria bonus: ritmo elegido

const NOTE_BEAT_SEC := 0.45

var _challenges: Array[SpellChallengeData] = []
var _solved_ids: Array[int] = []
var _rows_box: VBoxContainer
var _count_label: Label
var _title_label: Label
var _detail_label: Label
var _audio: NoteAudioPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.06, 0.88)
	add_child(dim)

	var box := VBoxContainer.new()
	box.name = "Caja"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(880, 0)
	box.position = Vector2(-440, -310)
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.name = "Titulo"
	title.text = "♪ Repertorio del Bardo ♪"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	title.add_theme_font_size_override("font_size", 30)
	_title_label = title
	box.add_child(title)

	_count_label = Label.new()
	_count_label.name = "Recuento"
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_label.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	_count_label.add_theme_font_size_override("font_size", 15)
	box.add_child(_count_label)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.custom_minimum_size = Vector2(880, 400)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "Filas"
	_rows_box.add_theme_constant_override("separation", 6)
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows_box)
	box.add_child(scroll)

	_detail_label = Label.new()
	_detail_label.name = "Detalle"
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.custom_minimum_size = Vector2(880, 0)
	_detail_label.add_theme_color_override("font_color", Color(0.6, 0.9, 0.85))
	_detail_label.add_theme_font_size_override("font_size", 14)
	box.add_child(_detail_label)

	var close_btn := Button.new()
	close_btn.name = "Cerrar"
	close_btn.text = "Cerrar (ESC)"
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close)
	box.add_child(close_btn)

	# Audio propio del repertorio: no depende del NoteAudioPlayer del mundo.
	_audio = NoteAudioPlayer.new()
	_audio.name = "RepertorioAudio"
	add_child(_audio)

	hide()


## Llena las filas. `solved_ids` son ids 1-based del guardado (mismo orden que
## el registro: id 1 -> indice 0). Si `bonus_ids` NO esta vacio, es la galeria
## del Bosque de los Ecos: solo se listan esos ids y cada fila de ritmo gana un
## boton «Jugar» que emite play_requested (bonus: no cuenta para la victoria).
func build(challenges: Array[SpellChallengeData], solved_ids: Array[int], bonus_ids: Array[int] = []) -> void:
	_challenges = challenges
	_solved_ids = solved_ids
	var bonus := not bonus_ids.is_empty()
	if _title_label != null:
		_title_label.text = "♪ Bosque de los Ecos ♪" if bonus else "♪ Repertorio del Bardo ♪"
	for c in _rows_box.get_children():
		c.queue_free()
	var unlocked := 0
	var shown := 0
	for i in challenges.size():
		if bonus and not bonus_ids.has(i + 1):
			continue
		shown += 1
		var data := challenges[i]
		var is_unlocked := solved_ids.has(i + 1)
		if is_unlocked:
			unlocked += 1
		var row := HBoxContainer.new()
		row.name = "Fila_%d" % (i + 1)
		row.add_theme_constant_override("separation", 12)

		var name_lbl := Label.new()
		name_lbl.text = "%d. %s" % [i + 1, data.title]
		name_lbl.custom_minimum_size = Vector2(440, 0)
		name_lbl.add_theme_color_override("font_color",
			Color(0.95, 0.85, 0.5) if is_unlocked else Color(0.45, 0.48, 0.6))
		row.add_child(name_lbl)

		var type_lbl := Label.new()
		type_lbl.text = SpellChallengeData.type_label(data.challenge_type)
		type_lbl.custom_minimum_size = Vector2(110, 0)
		type_lbl.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))
		row.add_child(type_lbl)

		var status_lbl := Label.new()
		status_lbl.text = "♪ despierto" if is_unlocked else "· dormido"
		status_lbl.custom_minimum_size = Vector2(120, 0)
		status_lbl.add_theme_color_override("font_color",
			Color(0.5, 0.9, 0.8) if is_unlocked else Color(0.45, 0.48, 0.6))
		row.add_child(status_lbl)

		if is_unlocked:
			var listen := Button.new()
			listen.name = "Escuchar_%d" % (i + 1)
			listen.text = "Escuchar"
			listen.pressed.connect(_listen.bind(i))
			row.add_child(listen)

		if bonus:
			var jugar := Button.new()
			jugar.name = "Jugar_%d" % (i + 1)
			jugar.text = "Jugar"
			jugar.pressed.connect(func() -> void: play_requested.emit(data))
			row.add_child(jugar)

		_rows_box.add_child(row)

	if bonus:
		_count_label.text = "%d ritmos antigos — bonus opcionales del bosque: no cuentan para la victoria" % shown
	else:
		_count_label.text = "%d de %d hechizos despiertos — cada hechizo resuelto despierta una cancion del repertorio" % [
			unlocked, challenges.size()]
	_detail_label.text = ""


## Suena la cancion del reto: progresion de notas (escala/intervalo) o taps de
## percusion sobre la rejilla del patron (ritmo).
func _listen(index: int) -> void:
	var data := _challenges[index]
	_audio.stop_all()
	if data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
		var beat_sec := 60.0 / data.bpm
		for b in data.rhythm_beats:
			var timer := get_tree().create_timer(float(b) * beat_sec)
			timer.timeout.connect(_audio.play_tap_sound)
		_detail_label.text = "Patrón: " + SpellChallengeData.notation(
			data.rhythm_beats, int(data.beats_per_bar), 2)
	else:
		var seq := data.required_note_sequence()
		_audio.play_progression(seq, NOTE_BEAT_SEC)
		_detail_label.text = "Melodía: " + " · ".join(seq)


func open() -> void:
	show()


func close() -> void:
	_audio.stop_all()
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()