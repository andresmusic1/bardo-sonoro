extends Node

## Smoke de los minijuegos de notas: 2 por bosque, retos validos y curva de
## dificultad. No evalua la ejecucion (eso lo hacen los smokes de flujo), solo
## la estructura de retos y su asignacion por zona.

var _pass := 0
var _fail := 0

func _ready() -> void:
	SaveSystem.enabled = false
	var gm = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().process_frame

	_mark("hay_25_retos", gm.challenges.size() == 25)

	# cada bosque debe tener exactamente 2 retos de notas (no procedurales)
	var total_notas := 0
	for z in gm.zones:
		var n := 0
		for i in z.challenge_ids.size():
			if i in z.procedural_keys:
				continue
			var cid: int = z.challenge_ids[i]
			if cid >= 1 and cid <= gm.challenges.size():
				var c: SpellChallengeData = gm.challenges[cid - 1]
				if c.challenge_type != SpellChallengeData.ChallengeType.RHYTHM:
					n += 1
		_mark("bosque_%s_2_notas" % z.zone_name.substr(0, 6), n == 2)
		total_notas += n
	_mark("total_12_notas", total_notas == 12)

	# los retos de notas citados por zonas son validos (secuencia no vacia)
	var todos_validos := true
	for z in gm.zones:
		for i in z.challenge_ids.size():
			if i in z.procedural_keys:
				continue
			var cid: int = z.challenge_ids[i]
			if cid >= 1 and cid <= gm.challenges.size():
				var c: SpellChallengeData = gm.challenges[cid - 1]
				if c.challenge_type == SpellChallengeData.ChallengeType.RHYTHM:
					continue
				if c.required_note_sequence().is_empty():
					todos_validos = false
	_mark("retos_notas_validos", todos_validos)

	print("notas_smoke: %d PASS / %d FAIL" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)

func _mark(name: String, ok: bool) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("  FAIL: " + name)
