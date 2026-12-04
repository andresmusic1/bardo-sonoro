extends Node

## Prueba headless de los SFX Freesound:
## 1) los .ogg estan importados y son AudioStream
## 2) cada .ogg tiene su .json de atribucion (licencia/autor/duracion)
## 3) el autoload Sfx tiene un reproductor con stream por cada evento
## 4) el overlay de retos tiene enganchados success/fail/click y corre sin crash
## 5) los scripts tocados (overlay, titulo, pausa, game_main) parsean

const SFX_DIR := "res://assets/audio/freesound/"

## evento_en_Sfx | asset
const CASES: Array[String] = [
	"success|sfx_success_sparkle.ogg",
	"fail|sfx_fail_short.ogg",
	"click|sfx_ui_click.ogg",
	"pickup|sfx_item_pickup.ogg",
	"cast|sfx_magic_cast_test.ogg",
]

const PARSE_CHECK: Array[String] = [
	"res://scripts/audio/sfx_player.gd",
	"res://scripts/ui/spell_cast_overlay.gd",
	"res://scripts/ui/title_screen.gd",
	"res://scripts/ui/pause_menu.gd",
	"res://scripts/main/game_main.gd",
]


func _ready() -> void:
	SaveSystem.enabled = false   # tests no deben escribir partida.cfg real
	var ok := true

	for entry: String in CASES:
		var parts: PackedStringArray = entry.split("|")
		var sfx_name: String = parts[0]
		var file: String = parts[1]
		var path: String = SFX_DIR + file
		if not ResourceLoader.exists(path):
			print("FAIL falta asset: ", path)
			ok = false
			continue
		var stream: Resource = load(path)
		if stream == null or not (stream is AudioStream):
			print("FAIL stream invalido: ", path)
			ok = false
			continue
		var meta_path: String = path.get_basename() + ".json"
		if not FileAccess.file_exists(meta_path):
			print("FAIL falta atribucion: ", meta_path)
			ok = false
			continue
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if meta == null or not (meta is Dictionary) or not meta.has("license") or not meta.has("username"):
			print("FAIL atribucion incompleta: ", meta_path)
			ok = false
			continue
		if not Sfx.has_sfx(sfx_name):
			print("FAIL Sfx sin stream para: ", sfx_name, " (", path, ")")
			ok = false
			continue
		print("OK sfx: ", sfx_name, " -> ", file, " [", String(meta["license"]),
				" ", String(meta["username"]), " ", "%.2f s" % float(meta.get("duration", 0.0)), "]")

	for path: String in PARSE_CHECK:
		var scr: GDScript = load(path)
		if scr == null or not (scr is GDScript) or not scr.can_instantiate():
			print("FAIL script no parsea: ", path)
			ok = false
		else:
			print("OK script: ", path)

	var overlay_script: GDScript = load("res://scripts/ui/spell_cast_overlay.gd")
	if overlay_script == null:
		print("FAIL no se pudo cargar spell_cast_overlay.gd")
		get_tree().quit(1)
		return

	var overlay: Control = overlay_script.new()
	add_child.call_deferred(overlay)
	await get_tree().process_frame

	for sfx_name: String in ["click", "success", "fail"]:
		if not overlay.call("has_sfx", sfx_name):
			print("FAIL overlay sin acceso a SFX: ", sfx_name)
			ok = false
		overlay.call("_play_sfx", sfx_name)   # debe correr sin crash
	overlay.call("_on_ui_click")
	print("OK hooks overlay: click/success/fail enganchados")

	overlay.queue_free()
	await get_tree().process_frame

	print("PASS SFX Freesound" if ok else "FAIL SFX Freesound")
	get_tree().quit(0 if ok else 1)
