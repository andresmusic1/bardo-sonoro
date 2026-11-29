class_name SaveSystem
extends RefCounted
## Guardado de partida en user://partida.cfg (ConfigFile). Guarda la zona
## actual y los ids de los retos resueltos (1-based, los mismos numeros que
## usan las zonas). El menu de titulo deja en `pending_load` el contenido del
## guardado y GameMain lo consume al arrancar ("Continuar").

const SAVE_PATH := "user://partida.cfg"

## Cargado pendiente que la pantalla de titulo entrega a GameMain.
static var pending_load: Dictionary = {}

## Si es false, save_game() NO escribe: los tests headless/GUI dejan de
## contaminar el guardado real del jugador (autoguardado al viajar de zona).
static var enabled := true


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func save_game(zone_index: int, solved_ids: Array[int]) -> bool:
	if not enabled:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("partida", "zona", zone_index)
	cfg.set_value("partida", "resueltos", solved_ids)
	return cfg.save(SAVE_PATH) == OK


## Devuelve {zona:int, resueltos:Array[int]} o {} si no hay guardado valido.
static func load_game() -> Dictionary:
	if not has_save():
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
