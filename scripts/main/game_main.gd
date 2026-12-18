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

var _solved: Dictionary = {}        # reto melódico -> true (persiste entre zonas)
## Minijuegos procedurales resueltos, clave "bosque_minijuego" (persiste en
## nivel.cfg por nivel; no toca el formato de partida.cfg).
var _solved_proc: Dictionary = {}
var _perfect_proc: Dictionary = {}   # slots procedurales en Tempo Perfecto (persiste en nivel.cfg)
## Marca de cada ritmo procedural resuelto: proc_key -> desvio maximo en ms
## (runtime; el "Tempo Perfecto" abre el Bosque de los Ecos).
var _proc_best: Dictionary = {}
## Config de cada slot procedural: proc_key -> RhythmForestConfig. El boton
## «RITMO RANDOM» regenera el patron activo con la misma config.
var _proc_cfgs: Dictionary = {}
## Minijuego bonus en curso (Bosque de los Ecos): no cuenta para la victoria.
var _bonus_active := false
var _pending_bonus: SpellChallengeData = null   # ritmo que arranca al cerrar la galeria
var _repertoire: RepertoireOverlay  # fase 7B: se crea a la primera apertura
var _logros_panel: LogrosOverlay  # panel de logros (se crea a la primera apertura)
var _active_portal: ChallengePortal
var _portals: Array[ChallengePortal] = []   # portales creados en la zona actual
var _rhythm_best: Dictionary = {}   # id reto -> {max_abs_ms, pct, rank} (mejor marca)
var _door_announced := false
var _door_note := ""
## Logros «Ecos del Ritmo»: contador de ritmos random resueltos e ids de
## insignias desbloqueadas (persisten por nivel en nivel.cfg).
var _logros_solves := 0
var _logros_ids: Array[String] = []
var _racha_actual := 0        # retos resueltos encadenados sin fallar (runtime)
var _racha_mejor := 0         # mejor racha (persiste en nivel.cfg)
var _solved_bonus: Dictionary = {}   # ritmos bonus del Bosque de los Ecos resueltos (persiste en nivel.cfg)
const PERFECTO_MS := 50.0              # desvio maximo por golpe para "Tempo Perfecto"
## Los 10 ritmos clasicos del registro (ids) que viven como bonus opcionales
## del Bosque de los Ecos (bosque 6): no cuentan para la victoria.
const RHYTHM_BONUS_IDS := [3, 6, 8, 9, 11, 12, 17, 18, 19, 20]
## Ritmos procedurales con tempo perfecto que abren el Bosque de los Ecos.
const PROC_DOOR_NEED := 6
## Nombre didáctico de cada figura rítmica (clave de peso en RhythmForestConfig).
const FIGURE_NAMES := {
	"negra": "negra",
	"blanca": "blanca",
	"corchea": "corchea",
	"corchea_pareja": "pareja de corcheas",
	"semicorchea": "semicorchea",
	"semicorchea_pareja": "pareja de semicorcheas",
	"sil_negra": "silencio de negra",
	"sil_corchea": "silencios de corchea",
	"sil_semicorchea": "silencios de semicorchea",
}
var _zone_index := 0
var _traveling := false
var _melodic_total := 0       # hechizos melódicos UNICOS del mundo (meta)
var _proc_total := 0          # slots de ritmo procedural del nivel (meta)
var _nivel := "iniciacion"    # nivel pedagógico activo (de nivel.cfg)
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
	overlay.random_requested.connect(_on_random_rhythm)
	controller.challenge_started.connect(_on_challenge_started)
	controller.challenge_solved.connect(_on_challenge_solved)
	controller.challenge_failed.connect(_on_challenge_failed)

	world.gate_entered.connect(_travel_next)
	world.return_entered.connect(_travel_prev)
	world.npc_entered.connect(_open_dialogue)
	dialogue.finished.connect(_on_dialogue_finished)
	pause.save_requested.connect(_on_menu_save)
	pause.quit_to_title.connect(_on_quit_to_title)
	pause.repertoire_requested.connect(_open_repertoire)
	pause.logros_requested.connect(_open_logros)

	# Meta doble: hechizos melódicos únicos (los .tres no procedurales, sin
	# secretos) + slots de ritmo procedural del nivel (2 por bosque). Los slots
	# procedurales ignoran su challenge_ids (marcador) y no cuentan como
	# melódicos; los bonus ocultos tampoco.
	#
	# ARRANQUE LIMPIO POR DEFECTO (opción 2): NO se carga el progreso
	# persistente de nivel.cfg (ritmos procedurales, logros, rachas, bonus).
	# Las auras de portal duran solo la sesión; para conservarlas el jugador
	# usa "Guardar partida" (menú de pausa), que vuelca el estado a partida.cfg.
	_nivel = SaveSystem.get_nivel()
	_solved_proc.clear()
	_logros_ids.clear()
	_perfect_proc.clear()
	_solved_bonus.clear()
	_logros_solves = 0
	_racha_actual = 0
	_racha_mejor = 0
	var melodic_unique := {}
	var proc_count := 0
	for z in zones:
		proc_count += z.procedural_keys.size()
		for i in z.challenge_ids.size():
			if z.procedural_keys.has(i):
				continue
			var mid: int = z.challenge_ids[i]
			if mid <= 0:
				continue   # marcador 0 = slot proc/bonus, no melodico
			if z.hidden_challenge_ids.has(mid):
				continue
			melodic_unique[mid] = true
	_melodic_total = melodic_unique.size()
	_proc_total = proc_count

	minimap.setup(world, player)

	# "Continuar" desde el titulo entrega el guardado pendiente (si existia).
	var pending := SaveSystem.take_pending_load()
	var start_zone := 0
	MusicPlayer.enabled = bool(pending.get("musica_on", true))
	Sfx.set_enabled(bool(pending.get("sfx_on", true)))   # "Sonido" también sobrevive al guardado
	# Protas elegido en el titulo (o en el guardado): "bardo" es el pelirrojo.
	_prota = String(pending.get("prota", SaveSystem.selected_prota))
	SaveSystem.player_name = String(pending.get("nombre", SaveSystem.player_name))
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
		if _proc_perfectos() >= PROC_DOOR_NEED:
			_door_announced = true
			_door_note = "✦ El Bosque de los Ecos espera en los Jardines Flotantes."
	_load_zone(start_zone)
	# La musica de fondo la arranca _load_zone -> play_zone_music (pista del
	# bosque). No se fuerza menu.mp3 aqui: eso pisaria la pista de la zona.


func _unhandled_input(event: InputEvent) -> void:
	if victory.visible:
		if event.is_action_pressed("ui_accept"):
			victory.hide_victory()
		return
	if _repertoire != null and _repertoire.visible:
		if event.is_action_pressed("ui_cancel"):
			_repertoire.close()
		return
	if _logros_panel != null and _logros_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			_logros_panel.close()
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

	# Un portal por cada casilla 1..9 de la cuadrícula. Las claves marcadas en
	# procedural_keys son slots de ritmo PROCEDURAL: se genera el patrón con
	# RhythmEngine (config del nivel/bosque/minijuego) en vez de un .tres.
	for p in _portals:
		# liberacion inmediata: si fuera queue_free, el nombre "Portal_N" seguiria
		# ocupado y los portales nuevos quedarian como nodos anonimos @Area2D@N.
		world.remove_child(p)
		p.free()
	_portals.clear()
	for key in world.portal_spawns:
		var portal_number := int(key) + 1
		var portal := ChallengePortal.new()
		portal.name = "Portal_%d" % portal_number
		portal.position = world.portal_spawns[key]
		var complete_now := false
		if int(key) == zone.bonus_portal_cell:
			# Bosque de los Ecos: los 10 ritmos clasicos como galeria bonus B&W,
			# oculta hasta PROC_DOOR_NEED ritmos procedurales en Tempo Perfecto.
			portal.bonus_gallery = true
			portal.monochrome = true
			portal.proc_key = "bonus"
			portal.master_door = true
			portal.challenge = challenges[RHYTHM_BONUS_IDS[0] - 1]
			if _proc_perfectos() < PROC_DOOR_NEED:
				portal.locked_hidden = true
				portal.visible = false
			if _solved_bonus.size() >= RHYTHM_BONUS_IDS.size():
				complete_now = true
		elif zone.procedural_keys.has(int(key)):
			# Slot procedural: ordinal 1..2 dentro del bosque (= indice de zona+1).
			var ordinal := zone.procedural_keys.find(int(key)) + 1
			var cfg := RhythmForestConfig.find(_nivel, _zone_index + 1, ordinal)
			if cfg == null:
				push_warning("Falta la config %s_b%d_m%d de '%s'." % [_nivel, _zone_index + 1, ordinal, zone.zone_name])
				continue
			portal.challenge = RhythmEngine.new(cfg).build_challenge()
			portal.proc_key = "%d_%d" % [_zone_index + 1, ordinal]
			_proc_cfgs[portal.proc_key] = cfg
			if _solved_proc.has(portal.proc_key):
				complete_now = true
		else:
			var challenge_id := 1
			if int(key) < zone.challenge_ids.size():
				challenge_id = zone.challenge_ids[int(key)]
			if challenge_id < 1 or challenge_id > challenges.size():
				push_warning("El portal %d de '%s' pide el reto %d y hay %d." % [portal_number, zone.zone_name, challenge_id, challenges.size()])
				continue
			portal.challenge = challenges[challenge_id - 1]
			if _solved.has(portal.challenge):
				complete_now = true
			if zone.hidden_challenge_ids.has(challenge_id):
				# Puerta oculta clasica: invisible e inofensiva hasta el Tempo Perfecto.
				portal.master_door = true
				if _proc_perfectos() < PROC_DOOR_NEED:
					portal.locked_hidden = true
					portal.visible = false
		portal.entered.connect(_open_challenge)
		world.add_child(portal)
		_portals.append(portal)
		# El halo se enciende DESPUES de entrar al arbol: set_completed necesita el
		# _glow que se crea en _ready(); pedirlo antes lo dejaba apagado al recargar
		# la zona, asi que el aura no persistia al viajar y volver (Ronda 66).
		if complete_now:
			portal.set_completed(false)

	camera.setup(player, world)
	minimap.refresh()
	ambient.play_zone(zone)
	MusicPlayer.play_zone_music(zone.music)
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
	)
	tween.tween_interval(0.2)
	tween.tween_property(fade, "modulate:a", 0.0, 0.55)
	tween.tween_callback(func() -> void: _traveling = false)


## Fundido a negro y vuelta al bosque anterior (portal central inferior).
func _travel_prev() -> void:
	# Del primer bosque no se vuelve a ninguna parte: no hay bosque previo.
	if _traveling or _active_portal != null or zones.size() < 2 or _zone_index == 0:
		return
	_traveling = true
	player.enabled = false
	Sfx.door()   # volver tambien suena a puerta

	var fade := $Fade/ColorRect
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.45)
	tween.tween_callback(func() -> void:
		_load_zone((_zone_index - 1 + zones.size()) % zones.size())
	)
	tween.tween_interval(0.2)
	tween.tween_property(fade, "modulate:a", 0.0, 0.55)
	tween.tween_callback(func() -> void: _traveling = false)


# ---------------------------------------------------------------- retos

func _open_challenge(portal: ChallengePortal) -> void:
	if _active_portal != null or _traveling or not player.enabled:
		return
	if portal.bonus_gallery:
		_open_bonus_gallery()
		return
	if portal.challenge == null:
		return
	_active_portal = portal
	overlay.set_random_visible(portal.proc_key != "")   # solo slots procedurales
	overlay.show_extra_note("")   # limpia avisos del reto anterior
	Sfx.door()   # la puerta del reto se abre al entrar al portal

	player.enabled = false
	overlay.visible = true
	controller.start_challenge(portal.challenge)


## Galeria del Bosque de los Ecos: los 10 ritmos clasicos como bonus opcionales
## del bosque 6 (ilustracion B&W). No cuenta para la victoria.
func _open_bonus_gallery() -> void:
	player.enabled = false
	Sfx.door()
	if _repertoire == null:
		_repertoire = RepertoireOverlay.new()
		_repertoire.name = "Repertorio"
		get_node("UI").add_child(_repertoire)
		_repertoire.closed.connect(_on_repertoire_closed)
		_repertoire.play_requested.connect(_play_bonus)
	_repertoire.build(challenges, _solved_ids(), RHYTHM_BONUS_IDS)
	_repertoire.open()


## El jugador eligio un ritmo bonus: se cierra la galeria y arranca (sin contar).
func _play_bonus(data: SpellChallengeData) -> void:
	_pending_bonus = data
	if _repertoire != null:
		_repertoire.close()


func _start_bonus(data: SpellChallengeData) -> void:
	_bonus_active = true
	overlay.show_extra_note("")
	Sfx.door()
	player.enabled = false
	overlay.visible = true
	controller.start_challenge(data)


## «RITMO RANDOM»: regenera el slot procedural activo con un patron nuevo de la
## MISMA config (nivel/bosque/minijuego) y reinicia demo + conteo.
func _on_random_rhythm() -> void:
	if _active_portal == null or _active_portal.proc_key == "":
		return
	var cfg: RhythmForestConfig = _proc_cfgs.get(_active_portal.proc_key)
	if cfg == null:
		return
	var data := RhythmEngine.new(cfg).build_challenge()
	_active_portal.challenge = data
	controller.start_challenge(data)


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
		"res://resources/challenges/arpegio_do_desc.tres",
		"res://resources/challenges/arpegio_sol_asc.tres",
		"res://resources/challenges/arpegio_sol_desc.tres",
		"res://resources/challenges/escala_la_menor.tres",
		"res://resources/challenges/escala_re_menor.tres",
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
	if _pending_bonus != null:
		var data := _pending_bonus
		_pending_bonus = null
		_start_bonus(data)


## Logros desde el menu de pausa: congela al jugador mientras esta abierto.
func _open_logros() -> void:
	if _logros_panel == null:
		_logros_panel = LogrosOverlay.new()
		_logros_panel.name = "Logros"
		get_node("UI").add_child(_logros_panel)
		_logros_panel.closed.connect(_on_logros_closed)
	if pause.is_open():
		pause.close()
	_logros_panel.build(_logros_ids, _forest_names())
	player.enabled = false
	_logros_panel.open()


func _on_logros_closed() -> void:
	player.enabled = true


## Nombres de cada bosque (para la descripcion de las insignias de bosque).
func _forest_names() -> Array:
	var names: Array[String] = []
	for z in zones:
		names.append(z.zone_name)
	return names


func _on_challenge_solved(_data: SpellChallengeData) -> void:
	if _bonus_active:
		# Bonus del Bosque de los Ecos: se juega y se sale; no cuenta para la
		# victoria ni despierta portales del mundo.
		_record_rhythm_best(_data)
		var bid := challenges.find(_data) + 1
		if RHYTHM_BONUS_IDS.has(bid) and not _solved_bonus.has(bid):
			_solved_bonus[bid] = true
			SaveSystem.add_bonus_solved(_nivel, bid)
			_evaluar_logros()
			if _solved_bonus.size() >= RHYTHM_BONUS_IDS.size() and _active_portal != null:
				_active_portal.set_completed(true)
		return
	if _active_portal == null:
		return
	_active_portal.activate()
	if _active_portal.proc_key != "":
		# Slot procedural: se rastrea por clave estable (bosque_minijuego) en
		# nivel.cfg, no por objeto (el patrón se regenera en cada carga).
		_solved_proc[_active_portal.proc_key] = true
		SaveSystem.add_progreso_procedural(_nivel, _active_portal.proc_key)
		_record_proc_best(_active_portal.proc_key)
		if float(_proc_best[_active_portal.proc_key]) <= PERFECTO_MS and not _perfect_proc.has(_active_portal.proc_key):
			_perfect_proc[_active_portal.proc_key] = true
			SaveSystem.add_perfect_proc(_nivel, _active_portal.proc_key)
		_logros_solves += 1
	else:
		_solved[_active_portal.challenge] = true
		_record_rhythm_best(_data)
	_racha_actual += 1
	if _racha_actual > _racha_mejor:
		_racha_mejor = _racha_actual
		SaveSystem.set_racha_mejor(_nivel, _racha_mejor)
	_evaluar_logros()
	SparkBurst.burst(world, _active_portal.position)
	_update_hud()
	# El reto ya NO se cierra solo a los 1.3 s: el overlay muestra el panel de
	# resultado (precision, perfectos/justos/fallados) y el jugador decide
	# repetir o volver al bosque (boton o ESC). La victoria se evalua al cerrar.


# ---------------------------------------------------------------- Logros

## Suma el logro tras resolver un slot procedural y guarda el estado.
func _evaluar_logros() -> void:
	var nuevos := Logros.evaluar(_logros_solves, _solved_proc, _forest_counts(),
		_perfect_proc.size(), _forest_complete_flags(),
		_hechizo_mastered(), _melodic_total, _racha_mejor, _solved_bonus.size())
	for id in nuevos:
		if not _logros_ids.has(id):
			_logros_ids.append(id)
			_anunciar_logro(id)
	SaveSystem.set_logros(_nivel, _logros_solves, _logros_ids)


## Numero de slots procedurales de cada bosque (para las insignias de bosque).
func _forest_counts() -> Array:
	var counts: Array[int] = []
	for z in zones:
		counts.append(z.procedural_keys.size())
	return counts


## Bool por bosque: completado = todos sus hechizos (no procedurales, sin secretos) resueltos.
func _forest_complete_flags() -> Array:
	var flags: Array[bool] = []
	for z in zones:
		var completo := true
		for i in z.challenge_ids.size():
			if z.procedural_keys.has(i):
				continue
			var mid: int = z.challenge_ids[i]
			if z.hidden_challenge_ids.has(mid):
				continue
			if not _solved.has(challenges[mid - 1]):
				completo = false
		flags.append(completo)
	return flags


## Hechizos fijos (no procedurales, sin secretos) resueltos en el mundo.
func _hechizo_mastered() -> int:
	var n := 0
	for z in zones:
		for i in z.challenge_ids.size():
			if z.procedural_keys.has(i):
				continue
			var mid: int = z.challenge_ids[i]
			if z.hidden_challenge_ids.has(mid):
				continue
			if _solved.has(challenges[mid - 1]):
				n += 1
	return n


## Avisa de un logro conseguido (reusa el aviso de puerta del overlay).
func _anunciar_logro(id: String) -> void:
	if id == Logros.APERTURA_ID:
		overlay.show_extra_note("🏆 ¡Primer logro! Se abren los Logros del Ritmo — se ven en el menu (ESC).")
	else:
		var nombre := Logros.nombre(id)
		if id.begins_with("completo_"):
			var f := int(id.get_slice("_", 1)) - 1
			var names := _forest_names()
			if f < names.size():
				nombre = "%s — completado" % names[f]
		overlay.show_extra_note("🏆 Logro conseguido: %s" % nombre)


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
	# Guardado EXPLICITO: volver al titulo NO guarda. Las auras duran solo la
	# sesion; para conservarlas el jugador usa "Guardar partida" en la pausa.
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
	_racha_actual = 0   # una falla rompe la racha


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
	_bonus_active = false
	if _solved.size() >= _melodic_total and _solved_proc.size() >= _proc_total \
			and not _victory_shown:
		_victory_shown = true
		Sfx.success()
		victory.show_victory()


## ¿Cuantos ritmos procedurales se resolvieron con desvio <= PERFECTO_MS?
func _proc_perfectos() -> int:
	var n := 0
	for k in _proc_best:
		if float(_proc_best[k]) <= PERFECTO_MS:
			n += 1
	return n


## Guarda la mejor marca de un ritmo classico del registro (bonus o nada).
## La puerta del Bosque de los Ecos la abre el Tempo Perfecto PROCEDURAL
## (_record_proc_best), no estos ritmos.
func _record_rhythm_best(data: SpellChallengeData) -> void:
	if data.challenge_type != SpellChallengeData.ChallengeType.RHYTHM:
		return
	var cid := challenges.find(data) + 1
	if cid < 1:
		return
	var res: Dictionary = controller.last_result
	var ms := float(res.get("max_abs_ms", 9999.0))
	if not _rhythm_best.has(cid) or ms < float(_rhythm_best[cid].get("max_abs_ms", 9999.0)):
		_rhythm_best[cid] = {
			"max_abs_ms": ms,
			"pct": int(res.get("accuracy_pct", 0)),
			"rank": String(res.get("rank", "")),
		}


## Guarda la mejor marca de un slot procedural y abre el Bosque de los Ecos
## cuando PROC_DOOR_NEED de ellos brillan con Tempo Perfecto.
func _record_proc_best(key: String) -> void:
	var res: Dictionary = controller.last_result
	var ms := float(res.get("max_abs_ms", 9999.0))
	if not _proc_best.has(key) or ms < float(_proc_best[key]):
		_proc_best[key] = ms
	if not _door_announced and _proc_perfectos() >= PROC_DOOR_NEED:
		_door_announced = true
		_open_tempo_door()


func _open_tempo_door() -> void:
	for p in _portals:
		if p.master_door and p.locked_hidden:
			p.reveal_door()
			SparkBurst.burst(world, p.position)
	_door_note = "✦ ¡El Bosque de los Ecos se ha abierto en los Jardines Flotantes!"
	overlay.show_extra_note(_door_note)


## Descripción breve de las figuras que se practican en el bosque actual:
## unión de las figuras con peso > 0 en sus dos configs procedurales del nivel.
## Se deriva de los .tres (fuente única de verdad): si cambian los pesos, la
## descripción cambia sola.
func _zone_figures_text() -> String:
	var seen: Array[String] = []
	for ordinal in [1, 2]:
		var cfg: RhythmForestConfig = _proc_cfgs.get("%d_%d" % [_zone_index + 1, ordinal])
		if cfg == null:
			continue
		for figure: String in cfg.weights:
			if float(cfg.weights[figure]) > 0.0 and not seen.has(figure):
				seen.append(figure)
	var names: Array[String] = []
	for figure in ["negra", "blanca", "corchea", "corchea_pareja", "semicorchea",
			"semicorchea_pareja", "sil_negra", "sil_corchea", "sil_semicorchea"]:
		if seen.has(figure) and FIGURE_NAMES.has(figure):
			names.append(String(FIGURE_NAMES[figure]))
	if names.is_empty():
		return ""
	return "Figuras del bosque: " + ", ".join(names)


func _update_hud() -> void:
	var lines: Array[String] = []
	if SaveSystem.player_name != "":
		lines.append(SaveSystem.player_name)
	lines.append("%s — hechizos dominados %d/%d" % [
		world.zone_name, _solved.size() + _solved_proc.size(), _melodic_total + _proc_total],
	)
	var figures := _zone_figures_text()
	if figures != "":
		lines.append(figures)
	lines.append("WASD mover · portal = reto · Espacio marcar · ENTER continuar · ESC menu")
	hud.text = "\n".join(lines)
	if _door_note != "":
		hud.text += "\n" + _door_note
