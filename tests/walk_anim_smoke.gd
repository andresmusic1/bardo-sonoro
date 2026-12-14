extends Node

## Smoke de la animacion de caminar: el ciclo 'walk' debe alternar las piernas
## abiertas (walk) y juntas (idle), no dos frames identicos.

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var p := Player.new()
	add_child(p)
	await get_tree().process_frame
	var sf: SpriteFrames = p._sprite.sprite_frames
	_mark("walk_2_frames", sf.get_frame_count("walk") == 2)
	var f0: Texture2D = sf.get_frame_texture("walk", 0)
	var f1: Texture2D = sf.get_frame_texture("walk", 1)
	_mark("walk_frames_distintos", f0 != null and f1 != null
		and f0.resource_path != f1.resource_path)
	_mark("idle_2_frames", sf.get_frame_count("idle") == 2)
	print("walk_anim_smoke: %d PASS / %d FAIL" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _mark(name: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: " + name)
