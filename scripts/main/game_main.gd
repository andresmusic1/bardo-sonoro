class_name GameMain
extends Node2D
## Orquestador del juego: une el mapa top-down con el motor musical. Tocar un
## portal abre el overlay con su reto (jugador congelado); al resolver, el
## portal despierta con chispas y el ambiente se "agacha" durante el duelo.
## La puerta dorada (X) viaja a la siguiente zona con fundido a negro. Al
## despertar todos los hechizos del mundo aparece la pantalla de victoria.
## Cableado en codigo, sin .tscn de conexiones.

@export var zones: Array[ZoneData] = []
## Retos globales: el id que usa cada zona selecciona el indice (id 1 -> 1o).
@export var challenges: Array[SpellChallengeData] = []

@onready var world: WorldMap = $WorldMap
@onready var player: Player = $Player
@onready var camera: GameCamera = $Camera
@onready var audio: NoteAudioPlayer = $Systems/NoteAudioPlayer
@onready var clock: MetronomeClock = $Systems/MetronomeClock
@onready var controller: SoundMagicController = $Systems/SoundMagicController
@onready var overlay: SpellCastOverlay = $UI/SpellCastOverlay
@onready var keyboard: VirtualKeyboard = $UI/VirtualKeyboard
@onready var hud: Label = $UI/HudLabel
@onready var minimap: Minimap = $UI/Minimap
@onready var victory: VictoryOverlay = $UI/VictoryOverlay
@onready var dialogue: DialogueOverlay = $UI/DialogueOverlay
@onready var pause: PauseMenu = $UI/PauseMenu
@onready var ambient: AmbientPlayer = $Systems/AmbientPlayer

var _solved: Dictionary = {}        # reto -> true (persiste entre zonas)
var _repertoire: RepertoireOverlay  # fase 7B: se crea a la primera apertura
var _active_portal: ChallengePortal
var _portals: Array[ChallengePortal] = []   # portales creados en la zona actual
var _rhythm_best: Dictionary = {}   # id reto -> {max_abs_ms, pct, rank} (mejor marca)
var _door_announced := false
var _door_note := ""
const MASTER_RHYTHM_IDS := [3, 6, 8]   # corcheas, marcha, duelo del bardo
const PERFECTO_MS := 50.0              # desvio maximo por golpe que abre la puerta secreta
var _zone_index := 0
var _traveling := false
var _total_portals := 0         # hechizos UNICOS repartidos por el mundo
var _victory_shown := false


var _prota: String = "bardo"


func _ready() -> void:
	# Mismo cableado que la arena de la Fase 1.
	controller.clock = clock
	controller.note_player = audio
	keyboard.note_player = audio
	overlay.bind_controller(controller)
	overlay.bind_clock(clock)
	overlay.set_next_label("Atrás")

	keyboard.note_pressed.connect(controller.register_note)
	overlay.preview_pressed.connect(_restart_current)
	overlay.restart_pressed.connect(_restart_current)
	overlay.next_pressed.connect(_on_flee)
	overlay.tap_pressed.connect(controller.register_tap)
	controller.challenge_started.connect(_on_challenge_started)
	controller.challenge_solved.connect(_on_challenge_solved)
	controller.challenge_failed.connect(_on_challenge_failed)

	world.gate_entered.connect(_travel_next)
	world.npc_entered.connect(_open_dialogue)
	dialogue.finished.connect(_on_dialogue_finished)
	pause.save_requested.connect(_on_menu_save)
	pause.quit_to_title.connect(_on_quit_to_title)
	pause.repertoire_requested.connect(_open_repertoire)

	# Total de hechizos distintos repartidos en portales (uno puede repetirse
	# en varias zonas; contar portales inflaria la meta y nunca se cerraria).
	var unique := {}
	for z in zones:
		for id in z.challenge_ids:
			if z.hidden_challenge_ids.has(id):
				continue   # el portal secreto no cuenta para la meta
			unique[id] = true
	_total_portals = unique.size()

	minimap.setup(world, player)

	# "Continuar" desde el titulo entrega el guardado pendiente (si existia).
	var pending := SaveSystem.take_pending_load()
	var start_zone := 0
	MusicPlayer.enabled = bool(pending.get("musica_on", true))
	Sfx.set_enabled(bool(pending.get("sfx_on", true)))   # "Sonido" también sobrevive al guardado
	# Protas elegido en el titulo (o en el guardado): "bardo" es el pelirrojo.
	_prota = String(pending.get("prota", SaveSystem.selected_prota))
	player.set_prota(_prota)
	if not pending.is_empty():
		for id: int in pending.get("resueltos", []):
			if id >= 1 and id <= challenges.size():
				_solved[challenges[id - 1]] = true
		start_zone = clampi(int(pending.get("zona", 0)), 0, zones.size() - 1)
		var stats_raw := String(pending.get("rango_stats", ""))
		if stats_raw != "":
			var parsed: Variant = JSON.parse_string(stats_raw)
			if parsed is Array:
				for e: Variant in parsed:
					var eid := int(e["id"])
					if eid >= 1 and eid <= challenges.size():
						_rhythm_best[eid] = {
							"max_abs_ms": float(e["max_abs_ms"]),
							"pct": int(e["pct"]),
							"rank": String(e["rank"]),
						}
		if _tempo_perfecto():
			_door_announced = true
			_door_note = "✦ La Puerta Oculta del Tempo espera en el Bosque Susurrante."
	_load_zone(start_zone)
	MusicPlayer.play_music()


func _unhandled_input(event: InputEvent) -> void:
	if victory.visible:
		if event.is_action_pressed("ui_accept"):
			victory.hide_victory()
		return
	if _repertoire != null and _repertoire.visible:
		if event.is_action_pressed("ui_cancel"):
			_repertoire.close()
		return
	if pause.is_open():
		if event.is_action_pressed("ui_cancel"):
			_close_pause()
		return
	if dialogue.is_open():
		if event.is_action_pressed("tap") or event.is_action_pressed("ui_accept"):
			dialogue.advance()
		elif event.is_action_pressed("ui_cancel"):
			dialogue.close()
		return
	if event.is_action_pressed("ui_cancel"):
		if _active_portal != null and not _traveling:
			# ESC interrumpe el reto en curso: de vuelta al bosque sin penalizar.
			_on_flee()
		elif _active_portal == null and not _traveling:
			_open_pause()
		return
	if _active_portal == null:
		return
	if event.is_action_pressed("tap"):
		controller.register_tap()
	elif event.is_action_pressed("ui_accept"):
		if controller.phase == SoundMagicController.Phase.DONE \
				or controller.phase == SoundMagicController.Phase.IDLE:
			_close_challenge()


# ---------------------------------------------------------------- zonas

func _load_zone(index: int) -> void:
	_zone_index = index
	var zone: ZoneData = zones[index]
	world.load_zone(zone)

	player.position = world.spawn_point
	player.velocity = Vector2.ZERO
	player.enabled = true

	# Un portal por cada casilla 1..9 de la cuadrícula; el numero elige el reto.
	for p in _portals:
		# liberacion inmediata: si fuera queue_free, el nombre "Portal_N" seguiria
		# ocupado y los portales nuevos quedarian como nodos anonimos @Area2D@N.
		world.remove_child(p)
		p.free()
	_portals.clear()
	for key in world.portal_spawns:
		var portal_number := int(key) + 1
		var challenge_id := 1
		if int(key) < zone.challenge_ids.size():
			challenge_id = zone.challenge_ids[int(key)]
		if challenge_id < 1 or challenge_id > challenges.size():
			push_warning("El portal %d de '%s' pide el reto %d y hay %d." % [portal_number, zone.zone_name, challenge_id, challenges.size()])
			continue
		var portal := ChallengePortal.new()
		portal.name = "Portal_%d" % portal_number
		portal.challenge = challenges[challenge_id - 1]
		portal.position = world.portal_spawns[key]
		if _solved.has(portal.challenge):
			portal.activate()
		if zone.hidden_challenge_ids.has(challenge_id):
			# Puerta oculta: invisible e inofensiva hasta dominar el tempo.
			portal.master_door = true
			if not _tempo_perfecto():
				portal.locked_hidden = true
				portal.visible = false
		portal.entered.connect(_open_challenge)
		world.add_child(portal)
		_portals.append(portal)

	camera.setup(player, world)
	minimap.refresh()
	ambient.play_zone(zone)
	# Cada zona impone su instrumento: las notas de los retos suenan a lira,
	# flauta o campana segun donde este el bardo.
	audio.set_timbre(zone.timbre)
	_update_hud()


## Fundido a negro y salto a la zona siguiente (en orden, con vuelta).
func _travel_next() -> void:
	if _traveling or _active_portal != null or zones.size() < 2:
		return
	_traveling = true
	player.enabled = false
	Sfx.door()   # cruzar a la siguiente zona tambien suena a puerta

	var fade := $Fade/ColorRect
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.45)
	tween.tween_callback(func() -> void:
		_load_zone((_zone_index + 1) % zones.size())
		_save_game()   # cambiar de zona siempre deja la partida a salvo
	)
	tween.tween_interval(0.2)
	tween.tween_property(fade, "modulate:a", 0.0, 0.55)
	tween.tween_callback(func() -> void: _traveling = false)


# ---------------------------------------------------------------- retos

func _open_challenge(portal: ChallengePortal) -> void:
	if _active_portal != null or _traveling or not player.enabled:
		return
	if portal.challenge == null:
		return
	_active_portal = portal
	overlay.show_extra_note("")   # limpia avisos del reto anterior
	Sfx.door()   # la puerta del reto se abre al entrar al portal

	player.enabled = false
	overlay.visible = true
	controller.start_challenge(portal.challenge)


## Muestra el piano solo en retos de notas (en ritmo estorbaría y choca con WASD)
## y lo ajusta a las notas del reto: va de la nota mas grave a la mas aguda de
## la escalera (p. ej. Sol4..Sol5 en la "Escala de Sol mayor") para que todas
## las notas del hechizo sean tocables.
func _on_challenge_started(data: SpellChallengeData) -> void:
	var rhythm := data.challenge_type == SpellChallengeData.ChallengeType.RHYTHM
	Sfx.cast()   # ya dentro del reto: el hechizo empieza a sonar
	keyboard.visible = not rhythm
	if not rhythm:
		var r := keyboard_range_for(data)
		# Escalas con bemol (Fa mayor): rotular la tecla como Sib y no como
		# La#, para que lo que ve el nino calce con la partitura.
		var flats := false
		for nota: String in data.target_notes:
			if nota.contains("b"):
				flats = true
		keyboard.set_range(r.x, r.y, flats)
	ambient.set_duck(true)
	MusicPlayer.set_duck(true)


## Rango de teclas para un reto de notas: desde la nota mas grave hasta la mas
## aguda de la secuencia requerida. Devuelve Vector2i(low_midi, cantidad).
## Si el traspaso no cupiera en las teclas fisicas del teclado, prioriza las
## agudas (la nota mas alta del hechizo nunca puede quedar fuera).
func keyboard_range_for(data: SpellChallengeData) -> Vector2i:
	var lo := -1
	var hi := -1
	for note in data.required_note_sequence():
		var m := NoteData.to_midi(note)
		if m < 0:
			continue
		if lo < 0 or m < lo:
			lo = m
		if hi < 0 or m > hi:
			hi = m
	if lo < 0:
		return Vector2i(60, 13)   # sin notas (ritmo): Do4..Do5 por defecto
	var max_keys: int = VirtualKeyboard.KEY_MAP.size()
	if hi - lo + 1 > max_keys:
		lo = hi - max_keys + 1
	return Vector2i(lo, hi - lo + 1)


func _restart_current() -> void:
	if _active_portal != null and controller.current_data != null:
		controller.start_challenge(controller.current_data)


## "Atrás": cierra el reto aunque no este resuelto (el portal queda azul).
func _on_flee() -> void:
	if _active_portal != null:
		_close_challenge()


## Registro global de retos en orden de id (id 1 -> indice 0), igual que las
## ext_resources de game_main.tscn. El titulo lo usa para el repertorio sin
## instanciar el mundo; repertoire_smoke verifica que coincide con la escena.
static func challenge_registry() -> Array[SpellChallengeData]:
	var paths := [
		"res://resources/challenges/escala_do_mayor.tres",
		"res://resources/challenges/intervalo_5ta_justa.tres",
		"res://resources/challenges/ritmo_corcheas.tres",
		"res://resources/challenges/arpegio_do.tres",
		"res://resources/challenges/escala_re_mayor.tres",
		"res://resources/challenges/ritmo_marchinga.tres",
		"res://resources/challenges/sube_y_baja.tres",
		"res://resources/challenges/duelo_bardo_oscuro.tres",
		"res://resources/challenges/ritmo_eterno.tres",
		"res://resources/challenges/arpegio_do_sol.tres",
		"res://resources/challenges/ritmo_contratiempo.tres",
		"res://resources/challenges/ritmo_vuelo.tres",
		"res://resources/challenges/escala_sol_mayor.tres",
		"res://resources/challenges/escala_mi_mayor.tres",
		"res://resources/challenges/escala_la_mayor.tres",
		"res://resources/challenges/escala_fa_mayor.tres",
		"res://resources/challenges/ritmo_pulso_espiral.tres",
		"res://resources/challenges/ritmo_eco_entrecortado.tres",
		"res://resources/challenges/ritmo_brisa_jardines.tres",
		"res://resources/challenges/ritmo_silencio_nubes.tres",
	]
	var out: Array[SpellChallengeData] = []
	for p in paths:
		out.append(load(p) as SpellChallengeData)
	return out


## Ids 1-based de los retos resueltos (los que usa el guardado y el repertorio).
func _solved_ids() -> Array[int]:
	var ids: Array[int] = []
	for i in challenges.size():
		if _solved.has(challenges[i]):
			ids.append(i + 1)
	return ids


## Repertorio desde el menu de pausa: congela al jugador mientras esta abierto.
func _open_repertoire() -> void:
	if _repertoire == null:
		_repertoire = RepertoireOverlay.new()
		_repertoire.name = "Repertorio"
		get_node("UI").add_child(_repertoire)
		_repertoire.closed.connect(_on_repertoire_closed)
	if pause.is_open():
		pause.close()
	_repertoire.build(challenges, _solved_ids())
	player.enabled = false
	_repertoire.open()


func _on_repertoire_closed() -> void:
	player.enabled = true


func _on_challenge_solved(_data: SpellChallengeData) -> void:
	if _active_portal == null:
		return
	_active_portal.activate()
	_solved[_active_portal.challenge] = true
	_record_rhythm_best(_data)
	SparkBurst.burst(world, _active_portal.position)
	_update_hud()
	_save_game()
	# El reto ya NO se cierra solo a los 1.3 s: el overlay muestra el panel de
	# resultado (precision, perfectos/justos/fallados) y el jugador decide
	# repetir o volver al bosque (boton o ESC). La victoria se evalua al cerrar.


# ---------------------------------------------------------------- NPCs y menu

func _open_dialogue(npc: BardNpc) -> void:
	if _active_portal != null or _traveling or pause.is_open() or dialogue.is_open():
		return
	if npc.data == null:
		return
	player.enabled = false
	# Chime corto de interaccion: avisa de que el sabio va a dar su consejo
	# (suena una sola vez por acercamiento, no cada frame).
	Sfx.talk()
	dialogue.open(npc.data)


func _on_dialogue_finished() -> void:
	player.enabled = true


func _open_pause() -> void:
	pause.open()
	player.enabled = false


func _close_pause() -> void:
	pause.close()
	player.enabled = true


func _on_menu_save() -> void:
	if _save_game():
		pause.flash("Partida guardada en user://partida.cfg")
	else:
		pause.flash("No se pudo guardar la partida")


func _on_quit_to_title() -> void:
	_save_game()
	get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")


## Serializa: zona actual + ids de retos resueltos (1-based, los mismos que
## usan las zonas en challenge_ids).
func _save_game() -> bool:
	var ids: Array[int] = []
	for ch in _solved:
		var idx := challenges.find(ch)
		if idx >= 0:
			ids.append(idx + 1)
	ids.sort()
	var stats: Array = []
	for k in _rhythm_best:
		stats.append({
			"id": k,
			"max_abs_ms": _rhythm_best[k]["max_abs_ms"],
			"pct": _rhythm_best[k]["pct"],
			"rank": _rhythm_best[k]["rank"],
		})
	return SaveSystem.save_game(_zone_index, ids, JSON.stringify(stats), MusicPlayer.enabled, _prota, Sfx.enabled)


func _on_challenge_failed(_reason: String) -> void:
	# El reto ya NO se cierra solo: el overlay muestra "Reintentar / Salir del
	# reto" y el jugador decide. Reintentar rehace demo + conteo desde cero.
	pass


func _close_challenge() -> void:
	controller.stop_challenge()
	overlay.visible = false
	keyboard.visible = false
	player.enabled = true
	ambient.set_duck(false)
	MusicPlayer.set_duck(false)
	# Devolver el instrumento de la zona por si el reto pidio uno propio.
	audio.set_timbre(zones[_zone_index].timbre)
	_active_portal = null
	if _solved.size() >= _total_portals and not _victory_shown:
		_victory_shown = true
		Sfx.success()
		victory.show_victory()


## ¿Todos los retos ritmicos maestros resueltos con desvio <= PERFECTO_MS?
func _tempo_perfecto() -> bool:
	for id in MASTER_RHYTHM_IDS:
		var st: Dictionary = _rhythm_best.get(id, {})
		if st.is_empty() or float(st.get("max_abs_ms", 9999.0)) > PERFECTO_MS:
			return false
	return true


## Guarda la mejor marca de un reto ritmico y abre la Puerta Oculta si es la
## marca que faltaba para el "Tempo Perfecto" en todos los ritmos.
func _record_rhythm_best(data: SpellChallengeData) -> void:
	if data.challenge_type != SpellChallengeData.ChallengeType.RHYTHM:
		return
	var cid := challenges.find(data) + 1
	if cid < 1:
		return
	var res: Dictionary = controller.last_result
	var ms := float(res.get("max_abs_ms", 9999.0))
	var was_open := _tempo_perfecto()
	if not _rhythm_best.has(cid) or ms < float(_rhythm_best[cid].get("max_abs_ms", 9999.0)):
		_rhythm_best[cid] = {
			"max_abs_ms": ms,
			"pct": int(res.get("accuracy_pct", 0)),
			"rank": String(res.get("rank", "")),
		}
	if not was_open and _tempo_perfecto() and not _door_announced:
		_door_announced = true
		_open_tempo_door()


func _open_tempo_door() -> void:
	for p in _portals:
		if p.master_door and p.locked_hidden:
			p.reveal_door()
			SparkBurst.burst(world, p.position)
	_door_note = "✦ ¡La Puerta Oculta del Tempo se ha abierto en el Bosque Susurrante!"
	overlay.show_extra_note(_door_note)


func _update_hud() -> void:
	hud.text = "%s — hechizos dominados %d/%d\nWASD mover · portal = reto · Espacio marcar · ENTER continuar · ESC menu" % [world.zone_name, _solved.size(), _total_portals]
	if _door_note != "":
		hud.text += "\n" + _door_note
