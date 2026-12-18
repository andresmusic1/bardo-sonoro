class_name PauseMenu
extends Control
## Menu de pausa (ESC): Reanudar / Guardar partida / Volver al titulo.
## + toggles "Musica" (banda de fondo) y "Sonido" (SFX de interfaz).
## Solo por codigo; los botones aceptan flechas + ENTER de forma nativa.

signal save_requested
signal quit_to_title
signal repertoire_requested
signal logros_requested

var _open := false
var _btn_resume: Button
var _btn_save: Button
var _btn_quit: Button
var _rep_btn: Button
var _logros_btn: Button
var _music_btn: Button
var _sfx_btn: Button
var _status: Label
var _title_label: Label


## Titulo del menu: nombre del jugador si lo hay, si no el nombre del juego.
func _title_text() -> String:
	var nm := SaveSystem.player_name
	return "— Bardo Sonoro —" if nm == "" else "— %s —" % nm


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false

	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var box := VBoxContainer.new()
	box.name = "Opciones"
	box.custom_minimum_size = Vector2(320, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var title := Label.new()
	title.name = "Titulo"
	title.text = _title_text()
	_title_label = title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)

	_btn_resume = _make_button("Reanudar", "ui_cancel o ESC")
	box.add_child(_btn_resume)
	_btn_resume.pressed.connect(close)
	_btn_save = _make_button("Guardar partida", "guarda en user://partida.cfg")
	box.add_child(_btn_save)
	_btn_save.pressed.connect(func() -> void:
		_btn_save.text = "Guardado ✔"
		save_requested.emit()
	)
	_btn_quit = _make_button("Volver al titulo", "sin salir del juego")
	box.add_child(_btn_quit)
	_btn_quit.pressed.connect(quit_to_title.emit)

	_rep_btn = _make_button("Repertorio", "canciones despiertas por hechizos resueltos")
	_rep_btn.name = "BotonRepertorio"
	box.add_child(_rep_btn)
	_rep_btn.pressed.connect(repertoire_requested.emit)

	_logros_btn = _make_button("Logros", "insignias por ritmos random resueltos")
	_logros_btn.name = "BotonLogros"
	box.add_child(_logros_btn)
	_logros_btn.pressed.connect(logros_requested.emit)

	_music_btn = _make_button("Música", "fondo musical en bucle (Soundtrack)")
	_music_btn.text = "Música: " + ("ON" if MusicPlayer.enabled else "OFF")
	box.add_child(_music_btn)
	_music_btn.pressed.connect(func() -> void:
		MusicPlayer.set_enabled(not MusicPlayer.enabled)
		_music_btn.text = "Música: " + ("ON" if MusicPlayer.enabled else "OFF")
	)

	_sfx_btn = _make_button("Sonido", "efectos de interfaz (botones, hechizos)")
	_sfx_btn.name = "BotonSonido"
	_sfx_btn.text = "Sonido: " + ("ON" if Sfx.enabled else "OFF")
	box.add_child(_sfx_btn)
	_sfx_btn.pressed.connect(func() -> void:
		Sfx.set_enabled(not Sfx.enabled)
		_sfx_btn.text = "Sonido: " + ("ON" if Sfx.enabled else "OFF")
	)

	_status = Label.new()
	_status.name = "Estado"
	_status.visible = false
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", Color(0.45, 0.9, 0.55))
	box.add_child(_status)


func _make_button(label: String, tip: String) -> Button:
	var b := Button.new()
	b.text = label
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func() -> void: Sfx.click())
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.13, 0.2)
	st.border_color = Color(0.5, 0.55, 0.75)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	b.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate()
	hov.bg_color = Color(0.2, 0.22, 0.34)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("focus", hov)
	return b


func is_open() -> bool:
	return _open


func open() -> void:
	_open = true
	visible = true
	# Refrescar el titulo (nombre) y los toggles: el guardado puede haber cambiado
	# musica/sfx/nombre despues de armar el menu (GameMain._ready corre despues
	# de los hijos, asi que aqui el nombre ya es el definitivo).
	_title_label.text = _title_text()
	_music_btn.text = "Música: " + ("ON" if MusicPlayer.enabled else "OFF")
	_sfx_btn.text = "Sonido: " + ("ON" if Sfx.enabled else "OFF")
	_btn_resume.grab_focus()


func close() -> void:
	_open = false
	visible = false


## Feedback breve en el menu (p. ej. "Partida guardada").
func flash(message: String) -> void:
	_status.text = message
	_status.visible = true
