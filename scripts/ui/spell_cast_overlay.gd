class_name SpellCastOverlay
extends Control
## HUD del reto musical: titulo, pista, progreso, medidor de puntos y feedback
## grande. En retos de RITMO ademas DIBUJA LA PARTITURA RITMICA: una linea de
## tiempo con compases, una marca por golpe esperado, un cursor que avanza con
## el metrronomo y el juicio de cada golpe (verde/amarillo/rojo).

signal preview_pressed
signal restart_pressed
signal next_pressed
signal tap_pressed
signal random_requested   # «RITMO RANDOM»: regenera el patron del slot procedural

@export var next_label_text: String = "Siguiente"  # en el mapa se usa como "Atras"

const SFX_DIR := "res://assets/audio/freesound/"

# Los SFX los administra el autoload Sfx (scripts/audio/sfx_player.gd):
# un AudioStreamPlayer por evento, con su .json de atribucion al lado.
@export var sfx_success_name: String = "success"
@export var sfx_fail_name: String = "fail"
@export var sfx_click_name: String = "click"

var _title: Label
var _hint: Label
var _sequence_label: Label
var _progress_label: Label
var _feedback: Label
var _score_caption: Label
var _beat_dots: Array[Panel] = []
var _dots_row: HBoxContainer
var _next_btn: Button
var _random_btn: Button           # «RITMO RANDOM» (solo slots procedurales)
var _failure_bar: VBoxContainer   # panel de resultado tras ganar o perder
var _extra_note_label: Label      # nota dorada extra (p. ej. apertura de la puerta oculta)
var _btn_left: Button             # "Reintentar"/"Repetir reto"
var _btn_right: Button            # "Salir"/"Volver al bosque"
var _result_right_success: String = "Volver al bosque"
var _result_right_fail: String = "Salir del reto"
var _failure_label: Label
var _challenge: SpellChallengeData
var _controller: SoundMagicController
var _clock: MetronomeClock

var _slot_results: Dictionary = {}   # hueco -> "perfect"|"ok"|"miss"
var _slot_offset_ms: Dictionary = {} # hueco -> desfase del golpe
var _demo_flash: Dictionary = {}     # hueco -> msec en que sono la demo
var _count_text: String = ""         # "4/3/2/1" durante el pre-conteo


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Fondo oscuro semitransparente: en el mapa "difumina" el mundo detras.
	# Bloqueador invisible de clicks sobre el mundo. El fondo oscuro ya no es
	# un ColorRect hijo (se pintaba DETRAS de _draw y apagaba el conteo y el
	# pentagrama): ahora se dibuja primero dentro de _draw.
	var blocker := Control.new()
	blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)

	var info := VBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_TOP_LEFT)
	info.position = Vector2(24, 18)
	info.custom_minimum_size = Vector2(900, 0)   # no invadir la zona del progreso
	info.add_theme_constant_override("separation", 6)
	add_child(info)

	_title = _make_label("", 30)
	_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_hint = _make_label("", 15)
	_hint.add_theme_color_override("font_color", Color(0.88, 0.90, 1.0))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(720, 0)
	_sequence_label = _make_label("", 20)
	_sequence_label.add_theme_color_override("font_color", Color(0.5, 0.9, 0.8))
	info.add_child(_title)
	info.add_child(_hint)
	info.add_child(_sequence_label)

	# Puntos del compas (arriba a la derecha): pulsan en cada beat.
	_dots_row = HBoxContainer.new()
	_dots_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_dots_row.position = Vector2(-260, 22)
	_dots_row.add_theme_constant_override("separation", 10)
	add_child(_dots_row)

	_progress_label = _make_label("", 16)
	_progress_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_progress_label.position = Vector2(-260, 62)
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_progress_label)

	_feedback = _make_label("", 40)
	_feedback.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_feedback.position = Vector2(-300, 120)
	_feedback.custom_minimum_size = Vector2(600, 60)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_feedback)

	_score_caption = _make_label("", 17)
	_score_caption.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_score_caption.position = Vector2(-350, 532)
	_score_caption.custom_minimum_size = Vector2(700, 30)
	_score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_caption.add_theme_color_override("font_color", Color(0.75, 0.78, 0.92))
	add_child(_score_caption)

	_build_buttons()
	_build_failure_bar()
	_build_dots(4)
	_connect_button_sfx()


## Click de interfaz en los botones del panel de resultado (el audio global
## lo pone el autoload Sfx; aqui solo se engancha la senal).
func _connect_button_sfx() -> void:
	for btn: Button in [_btn_left, _btn_right]:
		if btn != null and not btn.pressed.is_connected(_on_ui_click):
			btn.pressed.connect(_on_ui_click)


func _on_ui_click() -> void:
	_play_sfx(sfx_click_name)


func _play_sfx(sfx_name: String) -> void:
	if has_sfx(sfx_name):
		Sfx.play(sfx_name)


## El SFX esta disponible (autoload + asset presente).
func has_sfx(sfx_name: String) -> bool:
	return Sfx != null and Sfx.has_sfx(sfx_name)


## Enlaza el reloj: puntos del compas + cursor de la partitura.
func bind_clock(clock: MetronomeClock) -> void:
	_clock = clock
	clock.beat_tick.connect(_on_beat_tick)


## Enlaza el controlador para reflejar su estado en el HUD.
func bind_controller(controller: SoundMagicController) -> void:
	_controller = controller
	controller.challenge_started.connect(_on_challenge_started)
	controller.input_evaluated.connect(_on_input_evaluated)
	controller.progress_updated.connect(_on_progress)
	controller.challenge_solved.connect(_on_solved)
	controller.challenge_failed.connect(_on_failed)
	controller.tap_judged.connect(_on_tap_judged)
	controller.pattern_demo.connect(_on_pattern_demo)


func _build_buttons() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.position = Vector2(-460, 12)
	bar.add_theme_constant_override("separation", 8)
	for spec in [["Escuchar", preview_pressed], ["Repetir", restart_pressed],
			[next_label_text, next_pressed]]:
		var btn := Button.new()
		btn.text = String(spec[0])
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(spec[1].emit)
		if spec[1] == next_pressed:
			_next_btn = btn
		bar.add_child(btn)
	_random_btn = Button.new()
	_random_btn.name = "RitmoRandom"
	_random_btn.text = "RITMO RANDOM"
	_random_btn.focus_mode = Control.FOCUS_NONE
	_random_btn.visible = false   # solo se muestra en slots procedurales
	_random_btn.pressed.connect(random_requested.emit)
	bar.add_child(_random_btn)
	add_child(bar)


## Muestra/oculta «RITMO RANDOM»: solo en slots de ritmo procedural (el jugador
## puede pedir un patron nuevo de la misma config sin salir del reto).
func set_random_visible(show: bool) -> void:
	if _random_btn != null:
		_random_btn.visible = show


## Cambia el texto del boton de avance (p. ej. "Atras" desde el mapa).
func set_next_label(text: String) -> void:
	next_label_text = text
	if _next_btn != null:
		_next_btn.text = text


## Textos del boton derecho del panel de resultado (el modo iniciación los
## cambia a "Volver a la rejilla" / "Salir de la práctica").
func set_result_labels(right_success: String, right_fail: String) -> void:
	_result_right_success = right_success
	_result_right_fail = right_fail


## Panel de decision tras TERMINAR un reto (fallo o victoria): el reto NO se
## cierra solo; el jugador ve su resultado y decide seguir o volver al mapa.
func _build_failure_bar() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.position = Vector2(-380, 585)
	box.custom_minimum_size = Vector2(760, 100)
	box.add_theme_constant_override("separation", 12)
	_failure_label = _make_label("", 22)
	_failure_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Con ±ms y Rango la linea es larga: que envuelva dentro de la barra en
	# lugar de desbordarse por el borde derecho de la ventana.
	_failure_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_failure_label.custom_minimum_size = Vector2(740, 0)
	_failure_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.55))
	box.add_child(_failure_label)
	_extra_note_label = _make_label("", 20)
	_extra_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_extra_note_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.35))
	_extra_note_label.visible = false
	box.add_child(_extra_note_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var specs := [["↻ Reintentar", restart_pressed], ["Volver al bosque", next_pressed]]
	for i in 2:
		var btn := Button.new()
		btn.text = String(specs[i][0])
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(220, 46)
		btn.pressed.connect(specs[i][1].emit)
		row.add_child(btn)
		if i == 0:
			_btn_left = btn
		else:
			_btn_right = btn
	box.add_child(row)
	box.visible = false
	add_child(box)
	_failure_bar = box


## Nota dorada bajo el resultado (apertura de la Puerta Oculta, avisos special).
func show_extra_note(text: String) -> void:
	if _extra_note_label == null:
		return
	_extra_note_label.text = text
	_extra_note_label.visible = text != ""


## Muestra el panel de resultado. En victoria el texto trae la precision y
## los botones cambian a "Repetir reto / Volver al bosque".
func _show_result(success: bool, text: String) -> void:
	if _failure_bar == null:
		return
	_failure_label.text = text
	_failure_label.add_theme_color_override("font_color",
		Color(1.0, 0.85, 0.4) if success else Color(1.0, 0.62, 0.55))
	_btn_left.text = "↻ Repetir reto" if success else "↻ Reintentar"
	_btn_right.text = _result_right_success if success else _result_right_fail
	_failure_bar.visible = true


func _build_dots(count: int) -> void:
	for dot in _beat_dots:
		dot.queue_free()
	_beat_dots.clear()
	for i in count:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(22, 22)
		p.modulate = Color(0.28, 0.31, 0.45)
		_dots_row.add_child(p)
		_beat_dots.append(p)


func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


# ---------------------------------------------------------------- senales

func _on_challenge_started(data: SpellChallengeData) -> void:
	_challenge = data
	_slot_results.clear()
	_slot_offset_ms.clear()
	_demo_flash.clear()
	_count_text = ""
	if _failure_bar != null:
		_failure_bar.visible = false
	_title.text = "✦ %s  (%s)" % [data.title, SpellChallengeData.type_label(data.challenge_type)]
	_hint.text = data.hint
	match data.challenge_type:
		SpellChallengeData.ChallengeType.RHYTHM:
			# Instrucción ESCRITA: muestra el patrón repetido (se toca 2 veces)
			# + BPM. La banda de figuras de _draw complementa visualmente.
			_sequence_label.text = "Patrón: %s  ·  %d BPM" % [_pattern_text(data), int(data.bpm)]
		_:
			_sequence_label.text = "Secuencia: %s" % " → ".join(data.required_note_sequence())
	_build_dots(data.beats_per_bar)
	_on_progress(0, 1)
	_set_feedback("Preparando...", Color(0.75, 0.78, 0.92))


func _on_input_evaluated(result_text: String, is_accurate: bool) -> void:
	_set_feedback(result_text, Color(0.5, 0.95, 0.6) if is_accurate else Color(1.0, 0.55, 0.55))


func _on_progress(current: int, total: int) -> void:
	if total <= 1 and current == 0:
		_progress_label.text = ""
	else:
		_progress_label.text = "Progreso: %d / %d" % [current, total]


func _on_solved(data: SpellChallengeData) -> void:
	_set_feedback("✦ ¡Hechizo '%s' resuelto! ✦" % data.title, Color(1.0, 0.85, 0.35))
	_play_sfx(sfx_success_name)
	# Panel de resultado: el juego espera a que el jugador lo vea (se quito el
	# cierre automatico a los 1.3 s en game_main).
	var r: Dictionary = _controller.last_result if _controller != null else {}
	var text: String
	if bool(r.get("rhythm", false)):
		text = "Golpes %d/%d · exigido ±100 ms · perfectos %d · justos %d · fallados %d · ±%.0f ms · Rango: %s" % [
			int(r.get("perfect", 0)) + int(r.get("ok", 0)), int(r.get("total", 0)),
			int(r.get("perfect", 0)), int(r.get("ok", 0)), int(r.get("misses", 0)),
			float(r.get("max_abs_ms", 0.0)), String(r.get("rank", "")),
		]
	else:
		text = "Secuencia completa: %d/%d notas correctas  ·  fallos %d" % [
			int(r.get("notes_ok", 0)), int(r.get("total", 0)), int(r.get("errors", 0)),
		]
	_show_result(true, text + "   ·   ESC o «Volver» para salir")


func _on_failed(reason: String) -> void:
	_set_feedback("Hechizo fallido: %s" % reason, Color(1.0, 0.5, 0.5))
	_play_sfx(sfx_fail_name)
	if _failure_bar != null:
		_failure_label.text = "¿Quieres intentarlo otra vez? La partitura queda visible para ver qué golpe falló."
		_failure_bar.visible = true


func _on_tap_judged(slot_index: int, result: String, offset_ms: float) -> void:
	_slot_results[slot_index] = result
	_slot_offset_ms[slot_index] = offset_ms


func _on_pattern_demo(slot_index: int) -> void:
	_demo_flash[slot_index] = Time.get_ticks_msec()


func _on_beat_tick(beat_number: int, is_count_in: bool) -> void:
	if _beat_dots.is_empty():
		return
	var idx := beat_number % _beat_dots.size()
	var dot: Panel = _beat_dots[idx]
	dot.modulate = Color(0.4, 0.75, 1.0) if not is_count_in else Color(0.9, 0.6, 0.3)
	var tw := create_tween()
	tw.tween_property(dot, "modulate", Color(0.28, 0.31, 0.45), 0.22)
	if is_count_in and _challenge != null:
		_count_text = str(_challenge.count_in_beats - beat_number)
	else:
		_count_text = ""


func _set_feedback(text: String, color: Color) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", color)
	_feedback.pivot_offset = _feedback.size / 2.0
	_feedback.scale = Vector2.ONE
	var tw := create_tween()
	tw.tween_property(_feedback, "scale", Vector2(1.06, 1.06), 0.08)
	tw.tween_property(_feedback, "scale", Vector2.ONE, 0.12)


# ------------------------------------------------------- partitura ritmica

func _is_rhythm() -> bool:
	return _challenge != null \
		and _challenge.challenge_type == SpellChallengeData.ChallengeType.RHYTHM


## Refresco continuo mientras la partitura esta en pantalla (cursor vivo).
func _process(_delta: float) -> void:
	if not visible or not _is_rhythm():
		return
	queue_redraw()
	_update_score_caption()


## Texto de instruccion segun la fase del controlador.
func _update_score_caption() -> void:
	if _controller == null:
		_score_caption.text = ""
		return
	match _controller.phase:
		SoundMagicController.Phase.PREVIEW:
			_score_caption.text = "🔊 Escucha: cada marca se ilumina cuando suena su golpe"
		SoundMagicController.Phase.COUNT_IN:
			_score_caption.text = "Respira y prepara el dedo... el metrónomo va a contar"
		SoundMagicController.Phase.INPUT:
			_score_caption.text = "Toca ESPACIO justo cuando el cursor azul cruce cada marca ◉"
		_:
			_score_caption.text = ""


## Area del pentagrama ritmico dentro del overlay.
func _score_rect() -> Rect2:
	var left := 120.0
	return Rect2(left, size.y * 0.52, size.x - 240.0, 130.0)


## Puntos de la cabeza de una figura: elipse inclinada (-0.35 rad) como en
## notación real (eje mayor 15px, menor 10px).
func _note_head_points(cx: float, cy: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var t := TAU * float(i) / 16.0
		var ex := 7.5 * cos(t)
		var ey := 5.0 * sin(t)
		pts.append(Vector2(cx + ex * cos(rot) - ey * sin(rot),
			cy + ex * sin(rot) + ey * cos(rot)))
	return pts


func _draw() -> void:
	# Fondo oscuro del overlay: primera capa de _draw para que el pentagrama,
	# el cursor y el conteo queden ENCIMA con color pleno.
	draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(0.05, 0.06, 0.1, 0.82))
	if not _is_rhythm():
		return
	var rect := _score_rect()
	var total_beats := float(_challenge.beats_per_bar * (_controller.repeat_bars if _controller else 1))
	if total_beats <= 0.0:
		return
	var mid_y := rect.position.y + rect.size.y * 0.5

	# Panel de fondo.
	draw_rect(rect.grow(14.0), Color(0.09, 0.10, 0.17, 0.92))
	draw_rect(rect.grow(14.0), Color(0.32, 0.35, 0.52), false, 2.0)

	var beat_x := func(beat: float) -> float:
		return rect.position.x + (beat / total_beats) * rect.size.x

	# Linea del tiempo + rejilla de pulsos.
	draw_line(Vector2(rect.position.x, mid_y), Vector2(rect.end.x, mid_y),
		Color(0.55, 0.6, 0.8, 0.9), 3.0)
	var font := ThemeDB.fallback_font
	for b in int(total_beats) + 1:
		var strong := b % _challenge.beats_per_bar == 0
		var top := mid_y - (26.0 if strong else 14.0)
		draw_line(Vector2(beat_x.call(float(b)), top), Vector2(beat_x.call(float(b)), mid_y + 14.0),
			Color(0.42, 0.46, 0.65) if strong else Color(0.28, 0.31, 0.45), 2.0 if strong else 1.0)
		if b < int(total_beats):
			draw_string(font, Vector2(beat_x.call(float(b)) + 6.0, mid_y + 36.0), str(b + 1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.6, 0.64, 0.82))

	# Marcas del patron (los huecos que hay que golpear) y sus duraciones
	# sonoras reales (paralelas; el motor las emite desde los eventos).
	var positions := PackedFloat64Array()
	var durs := PackedFloat64Array()
	if _controller != null:
		positions = _controller.expected_beat_positions()
		durs = _controller.expected_beat_durations()
	var now_msec := Time.get_ticks_msec()
	var label_notes: Array[String] = []
	if _challenge.target_notes.size() == _challenge.rhythm_beats.size():
		label_notes = _challenge.target_notes
	# Banda de figuras SUPERIOR (parte alta del reto): cada figura alineada
	# sobre su marca del pentagrama. Los grupos del mismo pulso que suman 1.0
	# se unen con viga simple (corchea+par de semicorcheas, par+corchea...);
	# par PURO de semicorcheas, doble viga. Negra/blanca: cabeza sola. Sin
	# duraciones (clasicos con silencios): solo cabezas.
	if positions.size() > 0:
		var band_base := rect.position.y - 60.0
		var fig_col := Color(0.85, 0.88, 0.96, 0.95)
		var beam_col := Color(0.62, 0.68, 0.92, 0.9)
		for bar_start in [0.0, float(_challenge.beats_per_bar), float(2 * _challenge.beats_per_bar)]:
			if bar_start < total_beats:
				draw_line(Vector2(beat_x.call(bar_start), band_base - 38.0),
					Vector2(beat_x.call(bar_start), band_base + 9.0),
					Color(0.42, 0.46, 0.65, 0.8), 1.5)
		for i in positions.size():
			var x: float = beat_x.call(positions[i])
			var rot := -0.35
			var dval := -1.0
			if durs.size() == positions.size():
				dval = float(durs[i])
			if dval >= 1.99:
				# Blanca: cabeza HUECA (notación real).
				draw_polyline(_note_head_points(x, band_base, rot), fig_col, 2.0)
			else:
				draw_colored_polygon(_note_head_points(x, band_base, rot), fig_col)
			if dval >= 0.0 and dval < 0.99:
				# Plica desde el borde derecho de la cabeza (figuras < 1 pulso).
				var sx: float = x + 7.5 * cos(rot)
				draw_line(Vector2(sx, band_base - 2.0), Vector2(sx, band_base - 34.0), fig_col, 2.5)
		if durs.size() == positions.size():
			for g: Dictionary in SpellChallengeData.beam_groups(positions, durs):
				var bi: int = g["bi"]
				var bj: int = g["bj"]
				var sum: float = g["sum"]
				var x0: float = beat_x.call(positions[bi]) - 7.0
				var x1: float = beat_x.call(positions[bj - 1]) + 7.0
				if absf(sum - 1.0) < 0.01:
					# Grupo que cierra 1 pulso: viga simple que los une.
					draw_line(Vector2(x0, band_base - 34.0), Vector2(x1, band_base - 34.0), beam_col, 3.5)
				elif absf(sum - 0.5) < 0.01:
					var only_six := true
					for k in range(bi, bj):
						if absf(durs[k] - 0.25) > 0.01:
							only_six = false
					if only_six:
						# Par puro de semicorcheas: doble viga.
						draw_line(Vector2(x0, band_base - 34.0), Vector2(x1, band_base - 34.0), beam_col, 3.5)
						draw_line(Vector2(x0, band_base - 28.0), Vector2(x1, band_base - 28.0), beam_col, 3.5)
	for i in positions.size():
		var pos := Vector2(beat_x.call(positions[i]), mid_y)
		var result := String(_slot_results.get(i, ""))
		var col := Color(0.35, 0.38, 0.55)
		match result:
			"perfect":
				col = Color(0.40, 0.95, 0.55)
			"ok":
				col = Color(1.0, 0.85, 0.35)
			"miss":
				col = Color(1.0, 0.40, 0.40)
		# Brillito de la demo o aviso parpadeante si aun falta golpearlo.
		var flash_t := now_msec - int(_demo_flash.get(i, -99999))
		if flash_t < 320:
			draw_circle(pos, 22.0, Color(1.0, 0.85, 0.35, 0.85 * (1.0 - flash_t / 320.0)))
		elif result == "" and _controller != null and _controller.phase == SoundMagicController.Phase.INPUT:
			var pulse := 0.5 + 0.5 * sin(now_msec * 0.008)
			draw_circle(pos, 18.0, Color(0.5, 0.85, 1.0, 0.25 + 0.2 * pulse))
		draw_circle(pos, 13.0, col)
		if result == "miss":
			var k := 7.0
			draw_line(pos + Vector2(-k, -k), pos + Vector2(k, k), Color(0.1, 0.05, 0.08), 3.0)
			draw_line(pos + Vector2(-k, k), pos + Vector2(k, -k), Color(0.1, 0.05, 0.08), 3.0)
		elif result == "perfect":
			draw_line(pos + Vector2(-7.0, 0.0), pos + Vector2(-2.0, 5.0), Color(0.05, 0.2, 0.1), 2.5)
			draw_line(pos + Vector2(-2.0, 5.0), pos + Vector2(7.0, -5.0), Color(0.05, 0.2, 0.1), 2.5)
		if not label_notes.is_empty():
			draw_string(font, Vector2(pos.x - 30.0, mid_y - 30.0),
				label_notes[i % label_notes.size()], HORIZONTAL_ALIGNMENT_CENTER, 60.0, 13,
				Color(0.6, 0.9, 0.85))
		var off_ms := float(_slot_offset_ms.get(i, 0.0))
		if result in ["perfect", "ok"]:
			var sign_txt := "%+d ms" % int(roundf(off_ms))
			draw_string(font, Vector2(pos.x - 30.0, mid_y + 56.0), sign_txt,
				HORIZONTAL_ALIGNMENT_CENTER, 60.0, 12,
				Color(0.4, 0.95, 0.6) if absf(off_ms) < _challenge.tolerance_ms else Color(1.0, 0.8, 0.4))

	# Cursor del metrronomo (avanza solo durante cuenta y ejecucion).
	if _clock != null and _clock.is_running():
		var t := _clock.run_time_sec()
		if t >= 0.0:
			var cx := float(beat_x.call(_clock.time_to_beat(t)))
			cx = clampf(cx, rect.position.x, rect.end.x)
			draw_line(Vector2(cx, rect.position.y - 18.0), Vector2(cx, rect.position.y + rect.size.y + 18.0),
				Color(0.45, 0.8, 1.0, 0.95), 3.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 7.0, rect.position.y - 18.0),
				Vector2(cx + 7.0, rect.position.y - 18.0),
				Vector2(cx, rect.position.y - 8.0),
			]), Color(0.45, 0.8, 1.0))

	# Conteo de metronomo bien visible: numero dorado grande entre el feedback
	# (y~120-230) y el panel de la partitura (y~360).
	if _count_text != "":
		draw_string(font, Vector2(0.0, rect.position.y - 124.0), "CONTEO · prepara ESPACIO",
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Color(0.95, 0.72, 0.4, 1.0))
		draw_string(font, Vector2(0.0, rect.position.y - 36.0), _count_text,
			HORIZONTAL_ALIGNMENT_CENTER, size.x, 96, Color(1.0, 0.78, 0.35, 1.0))


# ------------------------------------------------------------------ ayuda

## Patron escrito con separacion de compases, sobre la rejilla de SEMICORCHEAS
## de cada compas: la duracion de cada golpe llega hasta el siguiente golpe o
## hasta el fin del pulso (lo que antes), y emite ♬ (par de semicorcheas), ♫
## (par de corcheas), ♩ (negra), ♪ (corchea) y · (silencio). Asi el texto
## coincide con los puntos de la partitura y con el ritmo real del reto,
## incluidas las semicorcheas (antes la rejilla de corcheas las colapsaba).
func _pattern_text(data: SpellChallengeData) -> String:
	var repeat := _controller.repeat_bars if _controller != null else 2
	return SpellChallengeData.notation(data.rhythm_beats, int(data.beats_per_bar), repeat)
