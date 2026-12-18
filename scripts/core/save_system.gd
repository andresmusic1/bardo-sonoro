class_name SaveSystem
extends RefCounted
## Guardado de partida en user://partida.cfg (ConfigFile). Guarda la zona
## actual y los ids de los retos resueltos (1-based, los mismos numeros que
## usan las zonas). El menu de titulo deja en `pending_load` el contenido del
## guardado y GameMain lo consume al arrancar ("Continuar").

const SAVE_PATH := "user://partida.cfg"

## Nivel pedagógico elegido en el menu inicial y progreso de los ritmos
## procedurales. Vive en user://nivel.cfg, FUERA de partida.cfg: el guardado
## de partida (SAVE_BUILD) no cambia de formato y las partidas antiguas no
## se descartan.
const NIVEL_PATH := "user://nivel.cfg"

## Sello de construccion: subirlo (11, 12, ...) cada vez que se entrega un
## build nuevo de playtest. Un guardado hecho con otro sello se DESCARTA al
## cargar: asi cada ronda de revision empieza con bosques limpios, sin
## "retos resueltos" heredados de pruebas anteriores.
const SAVE_BUILD := 31

## Cargado pendiente que la pantalla de titulo entrega a GameMain.
static var pending_load: Dictionary = {}

## Protas elegido en el titulo ("bardo", "prota_2", ...); GameMain lo consume
## cuando no hay guardado (partida nueva).
static var selected_prota: String = "bardo"

## Nombre del jugador (opcional, se escribe en el titulo). Se guarda dentro de
## partida.cfg y se restaura al "Continuar". Vive solo en memoria entre sesiones.
static var player_name: String = ""

## Nivel pedagógico activo (iniciacion|basico|intermedio|avanzado).
static var selected_nivel: String = "iniciacion"

## Si es false, save_game() NO escribe: los tests headless/GUI dejan de
## contaminar el guardado real del jugador (autoguardado al viajar de zona).
static var enabled := true


static func has_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	return _read_build() == SAVE_BUILD


static func _read_build() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return -1
	return int(cfg.get_value("partida", "build", -1))


static func save_game(zone_index: int, solved_ids: Array[int], stats_json: String = "", music_on: bool = true, prota: String = "bardo", sfx_on: bool = true) -> bool:
	if not enabled:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("partida", "zona", zone_index)
	cfg.set_value("partida", "resueltos", solved_ids)
	cfg.set_value("partida", "build", SAVE_BUILD)
	cfg.set_value("partida", "rango_stats", stats_json)
	cfg.set_value("partida", "musica_on", music_on)
	cfg.set_value("partida", "sfx_on", sfx_on)
	cfg.set_value("partida", "prota", prota)
	cfg.set_value("partida", "nombre", player_name)
	return cfg.save(SAVE_PATH) == OK


## Devuelve {zona:int, resueltos:Array[int]} o {} si no hay guardado valido.
## Un guardado de otra construccion se borra en el acto (no se hereda).
static func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	if _read_build() != SAVE_BUILD:
		delete_save()
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	var ids_raw: Variant = cfg.get_value("partida", "resueltos", [])
	var ids: Array[int] = []
	for v in ids_raw:
		ids.append(int(v))
	return {
		"zona": int(cfg.get_value("partida", "zona", 0)),
		"resueltos": ids,
		"rango_stats": String(cfg.get_value("partida", "rango_stats", "")),
		"musica_on": bool(cfg.get_value("partida", "musica_on", true)),
		"sfx_on": bool(cfg.get_value("partida", "sfx_on", true)),
		"prota": String(cfg.get_value("partida", "prota", "bardo")),
		"nombre": String(cfg.get_value("partida", "nombre", "")),
	}


static func delete_save() -> void:
	if has_save():
		var dir := DirAccess.open("user://")
		if dir != null:
			dir.remove("partida.cfg")


## Entrega (y limpia) el cargado pendiente puesto por el menu de titulo.
static func take_pending_load() -> Dictionary:
	var data := pending_load
	pending_load = {}
	return data


# ---------------------------------------------------------------- nivel

## Nivel pedagógico activo (persistido en nivel.cfg).
static func get_nivel() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		selected_nivel = String(cfg.get_value("nivel", "seleccion", "iniciacion"))
	return selected_nivel


static func set_nivel(nivel: String) -> void:
	selected_nivel = nivel
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)   # conserva el progreso de otros niveles
	cfg.set_value("nivel", "seleccion", nivel)
	cfg.save(NIVEL_PATH)


## Claves de minijuegos procedurales resueltos en un nivel ("bosque_minijuego").
static func get_progreso_procedural(nivel: String) -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		var v: Variant = cfg.get_value("progreso", nivel, [])
		return v if v is Array else []
	return []


static func add_progreso_procedural(nivel: String, key: String) -> void:
	if not enabled:
		return   # tests headless/GUI: no contaminan el nivel.cfg real
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)
	var arr: Array = cfg.get_value("progreso", nivel, [])
	if not arr.has(key):
		arr.append(key)
		cfg.set_value("progreso", nivel, arr)
	cfg.save(NIVEL_PATH)


## Logros «Ecos del Ritmo» del nivel: contador de ritmos random resueltos y
## ids de insignias desbloqueadas. Persisten en nivel.cfg (seccion "logros").
static func get_logros(nivel: String) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		var des: Variant = cfg.get_value("logros", nivel + "_des", [])
		return {
			"solves": int(cfg.get_value("logros", nivel + "_solves", 0)),
			"desbloqueados": des if des is Array else [],
		}
	return {"solves": 0, "desbloqueados": []}


static func set_logros(nivel: String, solves: int, desbloqueados: Array) -> void:
	if not enabled:
		return   # tests headless/GUI: no contaminan el nivel.cfg real
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)
	cfg.set_value("logros", nivel + "_solves", solves)
	cfg.set_value("logros", nivel + "_des", desbloqueados)
	cfg.save(NIVEL_PATH)


## Claves de slots procedurales resueltos en Tempo Perfecto (desvio <= PERFECTO_MS).
static func get_perfect_proc(nivel: String) -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		var v: Variant = cfg.get_value("perfectos", nivel, [])
		return v if v is Array else []
	return []


static func add_perfect_proc(nivel: String, key: String) -> void:
	if not enabled:
		return   # tests headless/GUI: no contaminan el nivel.cfg real
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)
	var arr: Array = cfg.get_value("perfectos", nivel, [])
	if not arr.has(key):
		arr.append(key)
		cfg.set_value("perfectos", nivel, arr)
	cfg.save(NIVEL_PATH)


## Mejor racha de retos resueltos sin fallar (persiste en nivel.cfg).
static func get_racha_mejor(nivel: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		return int(cfg.get_value("rachas", nivel, 0))
	return 0


static func set_racha_mejor(nivel: String, mejor: int) -> void:
	if not enabled:
		return   # tests headless/GUI: no contaminan el nivel.cfg real
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)
	if mejor > int(cfg.get_value("rachas", nivel, 0)):
		cfg.set_value("rachas", nivel, mejor)
		cfg.save(NIVEL_PATH)


## Ritmos bonus del Bosque de los Ecos resueltos (ids 1-based).
static func get_bonus_solved(nivel: String) -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(NIVEL_PATH) == OK:
		var v: Variant = cfg.get_value("bonus", nivel, [])
		return v if v is Array else []
	return []


static func add_bonus_solved(nivel: String, id: int) -> void:
	if not enabled:
		return   # tests headless/GUI: no contaminan el nivel.cfg real
	var cfg := ConfigFile.new()
	cfg.load(NIVEL_PATH)
	var arr: Array = cfg.get_value("bonus", nivel, [])
	if not arr.has(id):
		arr.append(id)
		cfg.set_value("bonus", nivel, arr)
	cfg.save(NIVEL_PATH)


static func clear_progreso() -> void:
	if FileAccess.file_exists(NIVEL_PATH):
		var dir := DirAccess.open("user://")
		if dir != null:
			dir.remove("nivel.cfg")
	selected_nivel = "iniciacion"
