extends Node
## Sonda del reloj: comprueba que el pre-contteo de 4 pulsos ocurre
## repartido en el tiempo (y no en rfaga) y que run_time_sec es negativo durante l.


func _ready() -> void:
	var clock := MetronomeClock.new()
	add_child(clock)
	await get_tree().process_frame
	clock.configure(96.0, 4, 4)
	var ticks: Array[String] = []
	clock.beat_tick.connect(func(b: int, ci: bool) -> void:
		ticks.append("%s%s@%.2fs" % ["C" if ci else "R", str(b), clock.run_time_sec()]))
	clock.count_in_done.connect(func() -> void: print("count_in_done at %.2fs" % clock.run_time_sec()))
	clock.start()
	await get_tree().create_timer(2.8).timeout
	clock.stop()
	print("ticks=", ticks)
	# El conteo debe ser 4 ticks C en run_time ~ -1.875,-1.25,-0.625,0 aprox.
	var count_ticks := 0
	for t in ticks:
		if String(t).begins_with("C"):
			count_ticks += 1
	print("CLOCK_PROBE count_ticks=", count_ticks, " first=", ticks[0] if not ticks.is_empty() else "none")
	get_tree().quit(0)
