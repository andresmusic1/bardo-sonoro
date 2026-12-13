extends Node
## Smoke masivo del motor rítmico único (ronda 45): miles de patrones para
## los 48 minijuegos. Comprueba rejilla de 16 unidades (4 tiempos exactos),
## figuras desbloqueadas por nivel, cero grupos de 4 semicorcheas, densidad,
## tempo en rango, variedad e historial, y que build_challenge() valida.


func _ready() -> void:
	SaveSystem.enabled = false
	var fails := 0
	var total := 0

	var configs := RhythmForestConfig.load_all()
	var ok_count := configs.size() == 48
	fails += 0 if ok_count else 1
	print("ENGINE configs=", configs.size(), " (esperado 48)")

	for cfg in configs:
		var engine := RhythmEngine.new(cfg)
		var distinct := {}
		var last_key := ""
		var immediate_repeats := 0
		var sound_events := 0
		for ev in cfg.weights:
			if not String(ev).begins_with("sil_") and float(cfg.weights[ev]) > 0.0:
				sound_events += 1
		# Config determinista (un solo evento sonoro y densidad fija): el
		# patrón es único por diseño (ej. iniciación b1: solo negras).
		var deterministic := sound_events == 1 and cfg.density_min == cfg.density_max
		for i in 60:
			var res: Dictionary = engine.generate(i)
			total += 1
			var beats: Array = res.beats
			var units: Array = res.units
			# 1. Reglas de la config (densidad, semicorcheas, rejilla).
			var problems := RhythmEngine.check_pattern(units, cfg)
			if not problems.is_empty():
				fails += 1
				print("ENGINE FAIL %s_b%d_m%d i=%d: %s" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, problems])
				continue
			# 2. Tiempos exactos: golpes dentro del compás 4/4.
			for b in beats:
				if float(b) < 0.0 or float(b) >= 4.0:
					fails += 1
					print("ENGINE FAIL fuera de compás %s_b%d_m%d i=%d b=%s" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, b])
			# 2b. Duraciones sonoras: paralelas a los golpes, valores válidos
			#     (0.25/0.5/1.0/2.0) y suma <= 4 (los silencios consumen
			#     rejilla sin aportar duración sonora).
			var durs: Array = res.durs
			if durs.size() != beats.size():
				fails += 1
				print("ENGINE FAIL duraciones %s_b%d_m%d i=%d %d vs %d" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, durs.size(), beats.size()])
			else:
				var dsum := 0.0
				var valid := true
				for d in durs:
					var dv := float(d)
					dsum += dv
					if abs(dv - 0.25) > 0.001 and abs(dv - 0.5) > 0.001 \
							and abs(dv - 1.0) > 0.001 and abs(dv - 2.0) > 0.001:
						valid = false
				if not valid:
					fails += 1
					print("ENGINE FAIL valor_dur %s_b%d_m%d i=%d durs=%s" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, durs])
				if dsum > 4.0 + 0.001:
					fails += 1
					print("ENGINE FAIL suma_durs %s_b%d_m%d i=%d s=%.3f" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, dsum])
			# 3. Granularidad por nivel: iniciación/básico en corcheas (0.5),
			#    intermedio/avanzado en semicorcheas (0.25).
			var step := 0.5
			if cfg.nivel == "intermedio" or cfg.nivel == "avanzado":
				step = 0.25
			for b in beats:
				if abs(float(b) / step - round(float(b) / step)) > 0.001:
					fails += 1
					print("ENGINE FAIL granularidad %s_b%d_m%d i=%d b=%s" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, b])
			# 4. Tempo en rango.
			if int(res.bpm) < cfg.bpm_min or int(res.bpm) > cfg.bpm_max:
				fails += 1
				print("ENGINE FAIL tempo %s_b%d_m%d i=%d bpm=%d" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, res.bpm])
			# 5. Densidad.
			if beats.size() < cfg.density_min or beats.size() > cfg.density_max:
				fails += 1
				print("ENGINE FAIL densidad %s_b%d_m%d i=%d n=%d" % [cfg.nivel, cfg.bosque, cfg.minijuego, i, beats.size()])
			# 6. Variedad y anti-repetición inmediata.
			distinct[_key_of(units)] = true
			if _key_of(units) == last_key:
				immediate_repeats += 1
			last_key = _key_of(units)
		# 7. El reto construido valida.
		var data: SpellChallengeData = engine.build_challenge(7)
		var vp := data.validate()
		if not vp.is_empty():
			fails += 1
			print("ENGINE FAIL validate %s_b%d_m%d: %s" % [cfg.nivel, cfg.bosque, cfg.minijuego, vp])
		if not deterministic and distinct.size() < 5:
			fails += 1
			print("ENGINE FAIL variedad %s_b%d_m%d distintas=%d" % [cfg.nivel, cfg.bosque, cfg.minijuego, distinct.size()])
		if distinct.size() >= 8 and immediate_repeats > 0:
			fails += 1
			print("ENGINE FAIL repeticiones inmediatas %s_b%d_m%d=%d" % [cfg.nivel, cfg.bosque, cfg.minijuego, immediate_repeats])

	print("ENGINE generados=", total, " fails=", fails)
	print("ENGINE PASS=", fails == 0, " fails=", fails)
	get_tree().quit(0 if fails == 0 else 1)


func _key_of(units: Array) -> String:
	var parts: Array[String] = []
	for u in units:
		parts.append(str(int(u)))
	return ",".join(parts)