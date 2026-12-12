class_name TitleScreen
extends Control
## Pantalla de titulo: fondo procedural, botones "Nueva partida" y
## "Continuar" (habilitado solo si hay guardado). Al elegir, entrega el
## cargado pendiente a SaveSystem.pending_load y salta a game_main.tscn.

const GAME_SCENE := "res://scenes/main/game_main.tscn"

var _btn_new: Button
var _btn_continue: Button
var _btn_iniciacion: Button
var _title: Label
var _protas: Array = []
var _prota_sel: int = 0
var _repertoire: RepertoireOverlay
var _editor: PatternEditorOverlay
var _iniciacion: IniciacionOverlay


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
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.name = "Caja"
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	_title = Label.new()
	_title.name = "Titulo"
	_title.text = "♪ BARDO SONORO ♪"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	_title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	_title.add_theme_constant_override("outline_size", 4)
	_title.add_theme_font_size_override("font_size", 52)
	box.add_child(_title)

	var sub := Label.new()
	sub.name = "Subtitulo"
	sub.text = "un RPG musical de hechizos y ritmo"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))
	sub.add_theme_font_size_override("font_size", 16)
	box.add_child(sub)

	box.add_child(_spacer(14))
	box.add_child(_make_protas_picker())

	box.add_child(_spacer(10))
	box.add_child(_make_nivel_picker())

	box.add_child(_spacer(28))

	_btn_new = _make_button("Nueva partida")
	_btn_new.pressed.connect(func() -> void:
		SaveSystem.pending_load = {}
		SaveSystem.selected_prota = String(_protas[_prota_sel]["id"])
		get_tree().change_scene_to_file(GAME_SCENE)
	)
	box.add_child(_btn_new)

	_btn_continue = _make_button("Continuar")
	_btn_continue.pressed.connect(func() -> void:
		SaveSystem.pending_load = SaveSystem.load_game()
		get_tree().change_scene_to_file(GAME_SCENE)
	)
	box.add_child(_btn_continue)

	# Modo iniciación (fase 8): practica libre de los minijuegos de ritmo,
	# sin mundo y sin guardado.
	_btn_iniciacion = _make_button("♪ Modo iniciación ♪")
	_btn_iniciacion.pressed.connect(_open_iniciacion)
	box.add_child(_btn_iniciacion)

	# Herramientas de fase 7B: repertorio (canciones despiertas) y editor de
	# patrones (rejilla 4/4, guardado en user://custom_patterns.cfg).
	var tools := HBoxContainer.new()
	tools.name = "Herramientas"
	tools.add_theme_constant_override("separation", 12)
	var rep_btn := _make_button("Repertorio del bardo")
	rep_btn.pressed.connect(_open_repertoire)
	tools.add_child(rep_btn)
	var ed_btn := _make_button("Editor de patrones")
	ed_btn.pressed.connect(_open_editor)
	tools.add_child(ed_btn)
	box.add_child(tools)

	box.add_child(_spacer(24))

	var help := Label.new()
	help.name = "Ayuda"
	help.text = "WASD/flechas: mover  ·  ESPACIO/ENTER: tocar y confirmar\n" + \
		"ESC: menu y guardar  ·  resuelta toda la música, el valle despierta"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	help.add_theme_font_size_override("font_size", 14)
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


## Repertorio del titulo: registro global + ids resueltos del guardado.
func _open_repertoire() -> void:
	if _repertoire == null:
		_repertoire = RepertoireOverlay.new()
		_repertoire.name = "Repertorio"
		add_child(_repertoire)
	_repertoire.build(GameMain.challenge_registry(), SaveSystem.load_game().get("resueltos", []))
	_repertoire.open()


func _open_editor() -> void:
	if _editor == null:
		_editor = PatternEditorOverlay.new()
		_editor.name = "EditorPatrones"
		add_child(_editor)
	_editor.open()


## Modo iniciación: rejilla de minijuegos de ritmo con el mismo sistema de
## reto del mundo (SpellCastOverlay + SoundMagicController), sin guardado.
func _open_iniciacion() -> void:
	if _iniciacion == null:
		_iniciacion = IniciacionOverlay.new()
		_iniciacion.name = "Iniciacion"
		add_child(_iniciacion)
		_iniciacion.build(GameMain.challenge_registry())
	_iniciacion.open()


func _make_button(label: String) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(300, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func() -> void: Sfx.click())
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


## Fila de protas seleccionables: uno por PNG generado con tools/prep_sprite.py.
func _make_protas_picker() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = "ProtaPicker"
	var lbl := Label.new()
	lbl.text = "Elige tu musico"
	lbl.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(lbl)
	var row := HBoxContainer.new()
	row.name = "ProtaRow"
	row.add_theme_constant_override("separation", 10)
	for i in range(Player.PROTAS.size()):
		var id: String = Player.PROTAS[i][0]
		var b := Button.new()
		b.name = "Prota" + str(i + 1)
		b.custom_minimum_size = Vector2(130.0, 170.0)
		var icon_path := "res://assets/sprites/" + id + "_card.png"
		if ResourceLoader.exists(icon_path):
			b.icon = load(icon_path)
			b.expand_icon = true
		b.pressed.connect(_select_prota.bind(i))
		row.add_child(b)
		_protas.append({"id": id, "button": b})
	col.add_child(row)
	_select_prota(0)
	return col


func _select_prota(i: int) -> void:
	_prota_sel = i
	for j in range(_protas.size()):
		var b: Button = _protas[j]["button"]
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.12, 0.13, 0.2)
		st.set_corner_radius_all(8)
		if j == i:
			st.border_color = Color(1.0, 0.84, 0.4)
			st.set_border_width_all(3)
		else:
			st.border_color = Color(0.25, 0.26, 0.34)
			st.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", st)
	SaveSystem.selected_prota = String(_protas[i]["id"])


## Fila de niveles pedagógicos (iniciación/básico/intermedio/avanzado). El
## elegido se persiste en nivel.cfg y cambia los nombres de los bosques.
const NIVELES := [
	["iniciacion", "Iniciación"],
	["basico", "Básico"],
	["intermedio", "Intermedio"],
	["avanzado", "Avanzado"],
]
var _niveles_btns: Array[Button] = []


func _make_nivel_picker() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "NivelRow"
	row.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.text = "Nivel"
	lbl.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	lbl.add_theme_font_size_override("font_size", 16)
	row.add_child(lbl)
	var actual := SaveSystem.get_nivel()
	for i in NIVELES.size():
		var id: String = NIVELES[i][0]
		var b := Button.new()
		b.name = "Nivel_" + id
		b.text = String(NIVELES[i][1])
		b.toggle_mode = true
		b.button_group = null
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(_select_nivel.bind(i))
		_niveles_btns.append(b)
		row.add_child(b)
		if id == actual:
			b.button_pressed = true
	return row


func _select_nivel(i: int) -> void:
	SaveSystem.set_nivel(String(NIVELES[i][0]))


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
