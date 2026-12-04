extends Node
## Smoke de la Ronda 12: musica de fondo (MusicPlayer), telon del titulo,
## ducking durante retos y toggle del menu de pausa. En headless no hay
## dispositivo de audio (DummyAudioServer): se verifican la estructura,
## los hooks y los flags, y las mediciones de volumen solo cuando hay
## audio real.

var fail := false
var audio_real: bool = false


func _ready() -> void:
	audio_real = DisplayServer.get_name() != "headless"
	SaveSystem.enabled = false
	print("MUSIC_SMOKE begin, audio_real=", audio_real)
	await _test_stream()
	await _test_fade_duck()
	await _test_game_integration()
	await _test_title_backdrop()
	await _test_forest_background()
	await _test_toggle()
	await _test_sfx_toggle()
	await _test_save_flag()
	var passed := not fail
	print("MUSIC_SMOKE PASS=***" + str(passed))
	get_tree().quit(0 if passed else 1)


func _check(cond: bool, label: String) -> void:
	if not cond:
		fail = true
		push_error("SMOKE FAIL: %s" % label)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _player() -> AudioStreamPlayer:
	for c in MusicPlayer.get_children():
		if c is AudioStreamPlayer:
			return c
	return null


func _vol(p: AudioStreamPlayer, target: float, label: String) -> void:
	if audio_real:
		_check(abs(p.volume_db - target) < 1.0, label + " (%.2f)" % p.volume_db)


## El Soundtrack.mp3 existe, dura ~200 s y queda en bucle perfecto.
func _test_stream() -> void:
	var stream: AudioStreamMP3 = load("res://assets/audio/soundtrack.mp3")
	_check(stream != null, "soundtrack.mp3 carga como AudioStreamMP3")
	if stream != null:
		var dur: float = stream.get_playback_length()
		_check(dur > 190.0 and dur < 210.0, "duracion entre 190 y 210 s (%.1f)" % dur)
		_check(stream.loop == true, "bucle activado en el .mp3")
	MusicPlayer.enabled = true
	MusicPlayer.play_music()
	await _frames(2)
	var p := _player()
	_check(p != null, "MusicPlayer cre su AudioStreamPlayer")
	_check(p != null and p.stream != null, "MusicPlayer carg el stream")
	if audio_real:
		_check(p.is_playing(), "musica suena tras play_music()")


## Fundido de entrada a -12 dB y ducking a -40 dB durante el minijuego.
func _test_fade_duck() -> void:
	var p := _player()
	await _wait(3.6)
	_vol(p, -12.0, "fundido de entrada llega a -12 dB")
	_check(MusicPlayer.DUCK_DB == -40.0, "el ducking apunta a -40 dB")
	MusicPlayer.set_duck(true)
	await _wait(0.6)
	_vol(p, -40.0, "ducking a -40 dB (banda casi inaudible)")
	MusicPlayer.set_duck(false)
	await _wait(0.6)
	_vol(p, -12.0, "el fondo vuelve a -12 dB")


## El juego arranca con la musica puesta y el ducking lo manejan los hooks
## de game_main (_on_challenge_started / _close_challenge) sin crashear.
func _test_game_integration() -> void:
	var game: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(game)
	await _frames(3)
	var p := _player()
	_check(p.stream != null, "el juego deja la musica cargada")
	var ritmo: SpellChallengeData = load("res://resources/challenges/ritmo_corcheas.tres")
	game._on_challenge_started(ritmo)
	await _wait(0.6)
	_vol(p, -40.0, "reto abierto: fondo agachado a -40 dB")
	game._close_challenge()
	await _wait(0.6)
	_vol(p, -12.0, "reto cerrado: fondo vuelve a -12 dB")
	game.queue_free()
	await _frames(2)


## El titulo muestra el bosque como telon y no rompe la musica.
func _test_title_backdrop() -> void:
	var title: TitleScreen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(title)
	await _frames(2)
	var bg := title.get_node("Fondo")
	_check(bg != null and bg.texture != null, "portada en el titulo")
	if bg != null and bg.texture != null:
		_check(String(bg.texture.resource_path).ends_with("portada.png"), "el titulo usa portada.png")
	if audio_real:
		_check(_player().is_playing(), "la musica sigue sonando en el titulo")
	title.queue_free()
	await _frames(2)


## Toggle ON/OFF del menu de pausa: OFF calla, ON reanuda con fundido.
func _test_toggle() -> void:
	MusicPlayer.set_enabled(false)
	await _wait(1.0)
	var p := _player()
	_check(not MusicPlayer.enabled, "flag OFF tras toggle")
	if audio_real:
		_check(not p.is_playing(), "toggle OFF detiene la musica")
	MusicPlayer.set_enabled(true)
	_check(MusicPlayer.enabled, "flag ON tras re-encender")
	await _wait(3.6)
	_vol(p, -12.0, "re-encendido sube a -12 dB")


## Toggle "Sonido" del menu de pausa: apaga los SFX sin tocar la musica.
func _test_sfx_toggle() -> void:
	var menu_script: GDScript = load("res://scripts/ui/pause_menu.gd")
	var menu: Control = menu_script.new()
	add_child.call_deferred(menu)
	await _frames(2)
	# El CenterContainer del menu no tiene nombre -> busqueda recursiva.
	var btn: Button = menu.find_child("BotonSonido", true, false) as Button
	_check(btn != null, "el menu de pausa tiene boton Sonido")
	if btn != null:
		_check(btn.text == "Sonido: ON", "boton Sonido arranca en ON")
		btn.emit_signal("pressed")
		_check(not Sfx.enabled, "pressed apaga los SFX")
		_check(btn.text == "Sonido: OFF", "el boton refleja OFF")
		Sfx.click()   # con SFX apagados no debe crashear
		btn.emit_signal("pressed")
		_check(Sfx.enabled, "pressed vuelve a encender los SFX")
		_check(btn.text == "Sonido: ON", "el boton refleja ON")
	_check(Sfx.has_sfx("click") and Sfx.has_sfx("success") and Sfx.has_sfx("fail"),
			"Sfx tiene click/success/fail")
	menu.queue_free()
	await _frames(2)


## El suelo de cada zona es la imagen del bosque de esa zona (zona 1 = bosque 1).
func _test_forest_background() -> void:
	var game: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(game)
	await _frames(2)
	var bg: Sprite2D = game.world.get_node("Fondo")
	_check(bg != null and bg.texture != null, "el suelo de la zona usa imagen de bosque")
	_check(String(bg.texture.resource_path).ends_with("bosque_1.png"), "zona 1 usa bosque 1 como suelo")
	game.queue_free()
	await _frames(2)


## Las preferencias de musica y de SFX viajan dentro del guardado.
func _test_save_flag() -> void:
	SaveSystem.enabled = true
	SaveSystem.save_game(0, [1], "", false, "bardo", false)
	var data := SaveSystem.load_game()
	_check(data.get("musica_on", true) == false, "flag musica viaja en el guardado")
	_check(data.get("sfx_on", true) == false, "flag sonido viaja en el guardado")
	SaveSystem.save_game(0, [1], "", true, "bardo", true)
	var back := SaveSystem.load_game()
	_check(back.get("musica_on", false) == true, "flag ON viaja en el guardado")
	_check(back.get("sfx_on", false) == true, "flag sonido ON viaja en el guardado")
	SaveSystem.delete_save()
	SaveSystem.enabled = false
