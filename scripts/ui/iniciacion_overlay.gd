class_name IniciacionOverlay
extends Control
## Modo Iniciación (fase 8): puerta de práctica libre a los minijuegos de
## ritmo. Reutiliza TODO el flujo existente — cada tarjeta es un reto RHYTHM
## del registro global y "Jugar" lanza el MISMO SpellCastOverlay +
## SoundMagicController + MetronomeClock + NoteAudioPlayer que usa el mundo
## (sin mundo, sin teclado y sin guardado: es práctica). Al salir del reto se
## vuelve a la rejilla de tarjetas; ESC cierra el modo y devuelve al titulo.
##
## Las tarjetas muestran la notación de la partitura con
## SpellChallengeData.notation (la misma fuente que el reto y el repertorio).

signal closed

var _challenges: Array[SpellChallengeData] = []   # solo RHYTHM, en orden de registro
var _current: SpellChallengeData = null
var _in_challenge := false

var _rejilla: GridContainer
var _hud: SpellCastOverlay
var _controller: SoundMagicController
var _clock: MetronomeClock
var _audio: NoteAudioPlayer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.06, 0.94)
	add_child(dim)

	var caja := VBoxContainer.new()
	caja.name = "Caja"
	caja.set_anchors_preset(Control.PRESET_CENTER)
	caja.custom_minimum_size = Vector2(920, 0)
	caja.position = Vector2(-460, -330)
	caja.add_theme_constant_override("separation", 10)
	add_child(caja)

	var titulo := Label.new()
	titulo.name = "Titulo"
	titulo.text = "♪ Modo Iniciación ♪"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	titulo.add_theme_font_size_override("font_size", 30)
	caja.add_child(titulo)

	var sub := Label.new()
	sub.name = "Subtitulo"
	sub.text = "Práctica libre de los minijuegos de ritmo — no se guarda la partida"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	sub.add_theme_font_size_override("font_size", 15)
	caja.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.custom_minimum_size = Vector2(920, 430)
	_rejilla = GridContainer.new()
	_rejilla.name = "Rejilla"
	_rejilla.columns = 2
	_rejilla.add_theme_constant_override("h_separation", 12)
	_rejilla.add_theme_constant_override("v_separation", 10)
	_rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rejilla)
	caja.add_child(scroll)

	var cerrar := Button.new()
	cerrar.name = "Cerrar"
	cerrar.text = "Cerrar (ESC)"
	cerrar.add_theme_font_size_override("font_size", 16)
	cerrar.pressed.connect(close)
	caja.add_child(cerrar)

	# --- Sistema de reto reutilizado (el mismo del mundo, sin mundo) ---
	_clock = MetronomeClock.new()
	_clock.name = "Reloj"
	add_child(_clock)
	_audio = NoteAudioPlayer.new()
	_audio.name = "Audio"
	add_child(_audio)
	_controller = SoundMagicController.new()
	_controller.name = "Controlador"
	_controller.clock = _clock
	_controller.note_player = _audio
	add_child(_controller)

	_hud = SpellCastOverlay.new()
	_hud.name = "Hud"
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.bind_controller(_controller)
	_hud.bind_clock(_clock)
	_hud.set_next_label("Volver")
	_hud.set_result_labels("Volver a la rejilla", "Salir de la práctica")
	_hud.visible = false
	add_child(_hud)

	_controller.challenge_started.connect(_on_challenge_started)
	_controller.challenge_failed.connect(_on_challenge_failed)
	_hud.preview_pressed.connect(_restart_current)
	_hud.restart_pressed.connect(_restart_current)
	_hud.next_pressed.connect(_exit_challenge)
	_hud.tap_pressed.connect(_controller.register_tap)


## Llena la rejilla con los retos RHYTHM del registro (orden de ids).
func build(challenges: Array[SpellChallengeData]) -> void:
	_challenges.clear()
	for c in challenges:
		if c.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
			_challenges.append(c)
	for ch in _rejilla.get_children():
		ch.queue_free()
	for i in _challenges.size():
		var data := _challenges[i]
		var card := VBoxContainer.new()
		card.name = "Tarjeta_%d" % (i + 1)
		card.custom_minimum_size = Vector2(440, 0)
		card.add_theme_constant_override("separation", 4)

		var t := Label.new()
		t.name = "Titulo"
		t.text = data.title
		t.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
		t.add_theme_font_size_override("font_size", 17)
		card.add_child(t)

		var nota := Label.new()
		nota.name = "Notacion"
		nota.text = SpellChallengeData.notation(data.rhythm_beats, int(data.beats_per_bar), 2)
		nota.add_theme_color_override("font_color", Color(0.6, 0.9, 0.85))
		nota.add_theme_font_size_override("font_size", 14)
		card.add_child(nota)

		var meta := Label.new()
		meta.name = "Meta"
		meta.text = "%d BPM · %d golpes por compás × %d compases" % [
			int(data.bpm), data.rhythm_beats.size(), _controller.repeat_bars]
		meta.add_theme_color_override("font_color", Color(0.55, 0.58, 0.75))
		meta.add_theme_font_size_override("font_size", 13)
		card.add_child(meta)

		var jugar := Button.new()
		jugar.name = "Jugar"
		jugar.text = "♪ Jugar"
		jugar.add_theme_font_size_override("font_size", 15)
		jugar.pressed.connect(_play.bind(i))
		card.add_child(jugar)

		_rejilla.add_child(card)


## Número de tarjetas de la rejilla (lo usa el smoke).
func card_count() -> int:
	return _rejilla.get_child_count()


## ¿Hay un reto en curso? (lo usa el smoke).
func in_challenge() -> bool:
	return _in_challenge


func _play(index: int) -> void:
	if index < 0 or index >= _challenges.size():
		return
	_current = _challenges[index]
	_in_challenge = true
	_rejilla.get_parent().get_parent().hide()   # ocultar la Caja (rejilla + titulo)
	_hud.visible = true
	_controller.start_challenge(_current)


func _restart_current() -> void:
	if _current != null:
		_controller.start_challenge(_current)


func _exit_challenge() -> void:
	_in_challenge = false
	_current = null
	_controller.stop_challenge()
	_hud.visible = false
	_hud.show_extra_note("")
	_rejilla.get_parent().get_parent().show()


func _on_challenge_started(_data: SpellChallengeData) -> void:
	Sfx.cast()
	MusicPlayer.set_duck(true)


func _on_challenge_failed(_reason: String) -> void:
	# El HUD ya muestra su panel de resultado (Reintentar / Salir); aquí no hay
	# mundo que reaccionar. El metrónomo de la demo se apaga con stop_challenge.
	pass


func open() -> void:
	show()


func close() -> void:
	if _in_challenge:
		_exit_challenge()
	_audio.stop_all()
	MusicPlayer.set_duck(false)
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _in_challenge:
		if event.is_action_pressed("tap"):
			_controller.register_tap()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			_exit_challenge()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_accept") \
				and (_controller.phase == SoundMagicController.Phase.DONE \
						or _controller.phase == SoundMagicController.Phase.IDLE):
			_exit_challenge()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()