class_name SaveSystem
extends RefCounted
## Guardado de partida en user://partida.cfg (ConfigFile). Guarda la zona
## actual y los ids de los retos resueltos (1-based, los mismos numeros que
## usan las zonas). El menu de titulo deja en `pending_load` el contenido del
## guardado y GameMain lo consume al arrancar ("Continuar").

const SAVE_PATH := "user://partida.cfg"

## Sello de construccion: subirlo (11, 12, ...) cada vez que se entrega un
## build nuevo de playtest. Un guardado hecho con otro sello se DESCARTA al
## cargar: asi cada ronda de revision empieza con bosques limpios, sin
## "retos resueltos" heredados de pruebas anteriores.
const SAVE_BUILD := 30

## Cargado pendiente que la pantalla de titulo entrega a GameMain.
static var pending_load: Dictionary = {}

## Protas elegido en el titulo ("bardo", "prota_2", ...); GameMain lo consume
## cuando no hay guardado (partida nueva).
static var selected_prota: String = "bardo"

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
