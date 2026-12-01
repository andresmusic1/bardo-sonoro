class_name TitleScreen
extends Control
## Pantalla de titulo: fondo procedural, botones "Nueva partida" y
## "Continuar" (habilitado solo si hay guardado). Al elegir, entrega el
## cargado pendiente a SaveSystem.pending_load y salta a game_main.tscn.

const GAME_SCENE := "res://scenes/main/game_main.tscn"

var _btn_new: Button
var _btn_continue: Button
var _title: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	_build()
	# Titulo con el primer bosque como telon y el fondo musical en bucle.
	MusicPlayer.play_music()
	# Si venimos del juego (boton "Volver al titulo"), el guardado en
	# memoria de GameMain ya quedo escrito en disco: refrescan los botones.
	_refresh_continue()
	_btn_new.grab_focus()


func _build() -> void:
	# Telon: el Bosque del Pulso Dormido cubre la pantalla; un velo oscuro
	# La portada (portada.png) es el telon del titulo; el bosque 1 es la
	# carta de la zona 1. Un velo suave (sin filtrar en headless) deja leer
	# el texto dorado.
	var bg := TextureRect.new()
	bg.name = "Fondo"
	bg.texture = load("res://assets/cards/portada.png")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = 6  # STRETCH_KEEP_ASPECT_COVERAGE (valor del enum)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var veil := ColorRect.new()
	veil.name = "Velo"
	veil.color = Color(0.02, 0.02, 0.05, 0.42)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	_title = Label.new()
	_title.name = "Titulo"
	_title.text = "♪ BARDO SONORO ♪"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	_title.add_theme_font_size_override("font_size", 52)
	box.add_child(_title)

	var sub := Label.new()
	sub.name = "Subtitulo"
	sub.text = "un RPG musical de hechizos y ritmo"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))
	sub.add_theme_font_size_override("font_size", 16)
	box.add_child(sub)

	box.add_child(_spacer(28))

	_btn_new = _make_button("Nueva partida")
	_btn_new.pressed.connect(func() -> void:
		SaveSystem.pending_load = {}
		get_tree().change_scene_to_file(GAME_SCENE)
	)
	box.add_child(_btn_new)

	_btn_continue = _make_button("Continuar")
	_btn_continue.pressed.connect(func() -> void:
		SaveSystem.pending_load = SaveSystem.load_game()
		get_tree().change_scene_to_file(GAME_SCENE)
	)
	box.add_child(_btn_continue)

	box.add_child(_spacer(24))

	var help := Label.new()
	help.name = "Ayuda"
	help.text = "WASD/flechas: mover  ·  ESPACIO/ENTER: tocar y confirmar\n" + \
		"ESC: menu y guardar  ·  resuelta toda la música, el valle despierta"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color(0.55, 0.58, 0.7))
	help.add_theme_font_size_override("font_size", 13)
	box.add_child(help)

	# Titulo con pulso suave.
	var tw := create_tween().set_loops()
	tw.tween_property(_title, "modulate", Color(1, 1, 1, 0.75), 1.2)
	tw.tween_property(_title, "modulate", Color(1, 1, 1, 1), 1.2)


func _refresh_continue() -> void:
	_btn_continue.disabled = not SaveSystem.has_save()
	if _btn_continue.disabled:
		_btn_continue.text = "Continuar (sin guardado)"
	else:
		_btn_continue.text = "Continuar"


func _make_button(label: String) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(300, 46)
	b.add_theme_font_size_override("font_size", 18)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.13, 0.2)
	st.border_color = Color(0.6, 0.52, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(5)
	b.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate()
	hov.bg_color = Color(0.22, 0.24, 0.36)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("focus", hov)
	var dis := st.duplicate()
	dis.bg_color = Color(0.08, 0.08, 0.12)
	dis.border_color = Color(0.25, 0.26, 0.34)
	b.add_theme_stylebox_override("disabled", dis)
	return b


func _spacer(height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


## Fondo: gradiente del valle + pentagrama con notas flotando.
func _draw() -> void:
	var sz := size
	if sz == Vector2.ZERO:
		return
	var top := Color(0.05, 0.06, 0.12)
	var bot := Color(0.10, 0.16, 0.12)
	var steps := 24
	for i in steps:
		var t := float(i) / float(steps)
		var line := top.lerp(bot, t)
		draw_rect(Rect2(0, sz.y * t, sz.x, sz.y / steps + 1.0), line)
	# pentagrama
	for i in 5:
		var y := sz.y * 0.32 + i * 14.0
		draw_line(Vector2(0, y), Vector2(sz.x, y), Color(1, 1, 1, 0.06), 1.0)
	# notas decorativas fijas (semilla estable por indice)
	var notes := [Vector2(0.08, 0.25), Vector2(0.2, 0.7), Vector2(0.35, 0.2),
		Vector2(0.62, 0.75), Vector2(0.78, 0.28), Vector2(0.9, 0.65)]
	for i in notes.size():
		var p := Vector2(notes[i].x * sz.x, notes[i].y * sz.y)
		var col := Color(0.95, 0.76, 0.31, 0.15)
		draw_circle(p + Vector2(0, 6), 5.0, col)
		draw_rect(Rect2(p + Vector2(4, -10), Vector2(2, 17)), col)
