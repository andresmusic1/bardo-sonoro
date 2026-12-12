class_name PatternEditorOverlay
extends Control
## Mini-editor de patrones ritmicos (fase 7B): rejilla de 16 semicorcheas
## (4/4), cursor con flechas, golpe con ESPACIO, BPM elegible, notacion viva
## con los mismos glifos que la partitura del reto y guardado de patrones en
## user://custom_patterns.cfg con Escuchar/Cargar/Borrar.
##
## Edita UN compás: los retos del mundo juegan el patron repetido (repeat_bars
## de SoundMagicController); el editor deja el patron base y la notacion se
## muestra con SpellChallengeData.notation (misma fuente que la partitura).

const SAVE_PATH := "user://custom_patterns.cfg"
const STEPS := 16            # semicorcheas de un compás 4/4
const STEP_BEAT := 0.25      # pulsos por paso
const BPMS: Array[int] = [60, 80, 100, 120, 140]

var _steps: Array[bool] = []
var _sel := 0
var _bpm := 100.0
var _step_buttons: Array[Button] = []
var _notation_label: Label
var _name_edit: LineEdit
var _bpm_option: OptionButton
var _list_box: VBoxContainer
var _audio: NoteAudioPlayer


func _ready() -> void:
	_steps.clear()
	for i in STEPS:
		_steps.append(false)

	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.name = "Fondo"
	dim.color = Color(0.02, 0.02, 0.06, 0.9)
	add_child(dim)

	var box := VBoxContainer.new()
	box.name = "Caja"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(900, 0)
	box.position = Vector2(-450, -320)
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "♪ Editor de patrones ♪"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	var tip := Label.new()
	tip.text = "←/→ mueven el cursor · ESPACIO marca y borra el golpe · un compás 4/4"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	tip.add_theme_font_size_override("font_size", 14)
	box.add_child(tip)

	var bpm_row := HBoxContainer.new()
	bpm_row.add_theme_constant_override("separation", 10)
	var bpm_lbl := Label.new()
	bpm_lbl.text = "BPM:"
	bpm_lbl.add_theme_color_override("font_color", Color(0.78, 0.81, 0.95))
	bpm_row.add_child(bpm_lbl)
	_bpm_option = OptionButton.new()
	_bpm_option.name = "BpmOption"
	for b in BPMS:
		_bpm_option.add_item(str(b))
	_bpm_option.select(_bpm_index(100.0))
	_bpm_option.item_selected.connect(_on_bpm_selected)
	bpm_row.add_child(_bpm_option)
	box.add_child(bpm_row)

	var grid := HBoxContainer.new()
	grid.name = "Rejilla"
	grid.add_theme_constant_override("separation", 6)
	for i in STEPS:
		var b := Button.new()
		b.name = "Paso_%d" % i
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(48, 44)
		b.pressed.connect(func() -> void: toggle_step(i))
		_step_buttons.append(b)
		grid.add_child(b)
	box.add_child(grid)

	_notation_label = Label.new()
	_notation_label.name = "Notacion"
	_notation_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notation_label.add_theme_color_override("font_color", Color(0.6, 0.9, 0.85))
	_notation_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_notation_label)

	var save_row := HBoxContainer.new()
	save_row.name = "FilaGuardar"
	save_row.add_theme_constant_override("separation", 10)
	_name_edit = LineEdit.new()
	_name_edit.name = "Nombre"
	_name_edit.placeholder_text = "Nombre del patrón"
	_name_edit.custom_minimum_size = Vector2(320, 0)
	save_row.add_child(_name_edit)
	var save_btn := Button.new()
	save_btn.name = "Guardar"
	save_btn.text = "Guardar patrón"
	save_btn.pressed.connect(save_current)
	save_row.add_child(save_btn)
	var play_btn := Button.new()
	play_btn.name = "Probar"
	play_btn.text = "Probar (suena)"
	play_btn.pressed.connect(play_demo)
	save_row.add_child(play_btn)
	box.add_child(save_row)

	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.custom_minimum_size = Vector2(900, 180)
	_list_box = VBoxContainer.new()
	_list_box.name = "Guardados"
	_list_box.add_theme_constant_override("separation", 6)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list_box)
	box.add_child(scroll)

	var close_btn := Button.new()
	close_btn.name = "Cerrar"
	close_btn.text = "Cerrar (ESC)"
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.pressed.connect(close)
	box.add_child(close_btn)

	_audio = NoteAudioPlayer.new()
	_audio.name = "EditorAudio"
	add_child(_audio)

	_rebuild_list()
	_refresh_steps()
	refresh_notation()
	hide()


func _on_bpm_selected(idx: int) -> void:
	_bpm = float(BPMS[idx])


## Golpes actuales en pulsos (rejilla de semicorcheas).
func beats() -> Array[float]:
	var out: Array[float] = []
	for i in STEPS:
		if _steps[i]:
			out.append(float(i) * STEP_BEAT)
	return out


func toggle_step(i: int) -> void:
	_steps[i] = not _steps[i]
	_sel = i
	_refresh_steps()
	refresh_notation()


func set_bpm(bpm: float) -> void:
	_bpm = bpm
	_bpm_option.select(_bpm_index(bpm))


## Indice del BPM dentro de BPMS (Array[int] no tiene .index() en GDScript 4.7).
static func _bpm_index(bpm: float) -> int:
	for i in BPMS.size():
		if BPMS[i] == int(round(bpm)):
			return i
	return 2


func refresh_notation() -> String:
	var text := SpellChallengeData.notation(beats(), 4, 1)
	_notation_label.text = text if text.strip_edges() != "" else "(silencio)"
	return text


func _refresh_steps() -> void:
	for i in STEPS:
		var b := _step_buttons[i]
		b.button_pressed = _steps[i]
		if i == _sel:
			b.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))
		elif _steps[i]:
			b.add_theme_color_override("font_color", Color(0.95, 0.76, 0.31))
		else:
			b.add_theme_color_override("font_color", Color(0.6, 0.65, 0.8))


## Guarda el patron actual con nombre (por defecto "Patrón N"). Devuelve false
## si el patron esta vacio. ConfigFile no tiene enumeracion de secciones en
## Godot 4.7: el contador vive en meta/count.
func save_current() -> bool:
	var bs := beats()
	if bs.is_empty():
		return false
	var name := _name_edit.text.strip_edges()
	var cfg := _read_cfg()
	var count := int(cfg.get_value("meta", "count", 0))
	if name == "":
		name = "Patrón %d" % (count + 1)
	cfg.set_value("p%d" % count, "name", name)
	cfg.set_value("p%d" % count, "bpm", _bpm)
	cfg.set_value("p%d" % count, "beats", bs)
	cfg.set_value("meta", "count", count + 1)
	cfg.save(SAVE_PATH)
	_name_edit.text = ""
	_rebuild_list()
	return true


## Patrones guardados: [{name, bpm, beats}] en orden de seccion.
func saved_patterns() -> Array[Dictionary]:
	var cfg := _read_cfg()
	var count := int(cfg.get_value("meta", "count", 0))
	var out: Array[Dictionary] = []
	for i in count:
		out.append({
			"name": String(cfg.get_value("p%d" % i, "name", "?")),
			"bpm": float(cfg.get_value("p%d" % i, "bpm", 100.0)),
			"beats": cfg.get_value("p%d" % i, "beats", []),
		})
	return out


func _read_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SAVE_PATH):
		cfg.load(SAVE_PATH)
	return cfg


## Suena el patron actual (o el indicado) como percusion sobre su rejilla.
func play_demo(beats_override: Array[float] = [], bpm_override: float = -1.0) -> void:
	_audio.stop_all()
	var bs: Array[float] = beats_override if not beats_override.is_empty() else beats()
	var bpm := bpm_override if bpm_override > 0.0 else _bpm
	var beat_sec := 60.0 / bpm
	for b in bs:
		var timer := get_tree().create_timer(float(b) * beat_sec)
		timer.timeout.connect(_audio.play_tap_sound)


func load_pattern(idx: int) -> void:
	var patterns := saved_patterns()
	if idx < 0 or idx >= patterns.size():
		return
	var p := patterns[idx]
	for i in STEPS:
		_steps[i] = false
	for b in p["beats"]:
		var s := int(round(float(b) / STEP_BEAT))
		if s >= 0 and s < STEPS:
			_steps[s] = true
	set_bpm(float(p["bpm"]))
	_name_edit.text = String(p["name"])
	_sel = 0
	_refresh_steps()
	refresh_notation()


func delete_pattern(idx: int) -> void:
	var patterns := saved_patterns()
	if idx < 0 or idx >= patterns.size():
		return
	patterns.remove_at(idx)
	if patterns.is_empty():
		if FileAccess.file_exists(SAVE_PATH):
			DirAccess.open("user://").remove("custom_patterns.cfg")
	else:
		var cfg := ConfigFile.new()
		for i in patterns.size():
			var p := patterns[i]
			cfg.set_value("p%d" % i, "name", String(p["name"]))
			cfg.set_value("p%d" % i, "bpm", float(p["bpm"]))
			cfg.set_value("p%d" % i, "beats", p["beats"])
		cfg.set_value("meta", "count", patterns.size())
		cfg.save(SAVE_PATH)
	_rebuild_list()


func _rebuild_list() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	var patterns := saved_patterns()
	if patterns.is_empty():
		var empty := Label.new()
		empty.text = "Aún no hay patrones guardados."
		empty.add_theme_color_override("font_color", Color(0.5, 0.53, 0.68))
		_list_box.add_child(empty)
		return
	for i in patterns.size():
		var p := patterns[i]
		var row := HBoxContainer.new()
		row.name = "Guardado_%d" % i
		row.add_theme_constant_override("separation", 10)
		var lbl := Label.new()
		lbl.text = "%s · %d BPM · %s" % [
			String(p["name"]), int(p["bpm"]),
			SpellChallengeData.notation(p["beats"], 4, 1)]
		lbl.custom_minimum_size = Vector2(560, 0)
		lbl.add_theme_color_override("font_color", Color(0.85, 0.88, 1.0))
		row.add_child(lbl)
		var listen := Button.new()
		listen.name = "Escuchar_%d" % i
		listen.text = "Escuchar"
		listen.pressed.connect(play_demo.bind(p["beats"], float(p["bpm"])))
		row.add_child(listen)
		var load_btn := Button.new()
		load_btn.name = "Cargar_%d" % i
		load_btn.text = "Cargar"
		load_btn.pressed.connect(load_pattern.bind(i))
		row.add_child(load_btn)
		var del := Button.new()
		del.name = "Borrar_%d" % i
		del.text = "Borrar"
		del.pressed.connect(delete_pattern.bind(i))
		row.add_child(del)
		_list_box.add_child(row)


func open() -> void:
	show()


func close() -> void:
	_audio.stop_all()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tap"):
		toggle_step(_sel)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_sel = (_sel + 1) % STEPS
		_refresh_steps()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_sel = (_sel + STEPS - 1) % STEPS
		_refresh_steps()
		get_viewport().set_input_as_handled()