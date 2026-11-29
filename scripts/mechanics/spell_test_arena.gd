extends Control
## Escena de prueba de la Fase 1: une audio, reloj, controlador y UI.
## No hay mapa top-down ni personaje todavia: es una "arena" para iterar
## los retos musicales. Asigna tus .tres en `challenges` (Inspector).

@export var challenges: Array[SpellChallengeData] = []
@export var autostart_first: bool = true
@export var loop_challenges: bool = true

var _index := 0

@onready var note_player: NoteAudioPlayer = $NoteAudioPlayer
@onready var clock: MetronomeClock = $MetronomeClock
@onready var controller: SoundMagicController = $SoundMagicController
@onready var overlay: SpellCastOverlay = $SpellCastOverlay
@onready var keyboard: VirtualKeyboard = $VirtualKeyboard


func _ready() -> void:
	# Cableado en codigo (robusto, sin conexiones manuales en el editor).
	controller.clock = clock
	controller.note_player = note_player
	keyboard.note_player = note_player
	overlay.bind_controller(controller)
	overlay.bind_clock(clock)

	keyboard.note_pressed.connect(controller.register_note)
	overlay.preview_pressed.connect(_on_preview)
	overlay.restart_pressed.connect(func() -> void: _start_current())
	overlay.next_pressed.connect(_on_next)
	overlay.tap_pressed.connect(controller.register_tap)

	if autostart_first and not challenges.is_empty():
		await get_tree().process_frame
		_start_current()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("tap"):
		controller.register_tap()
	elif event.is_action_pressed("ui_accept") and \
			(controller.phase == SoundMagicController.Phase.DONE or controller.phase == SoundMagicController.Phase.IDLE):
		_on_next()


func _start_current() -> void:
	if challenges.is_empty():
		return
	controller.start_challenge(challenges[_index])


func _on_next() -> void:
	if challenges.is_empty():
		return
	_index += 1
	if _index >= challenges.size():
		_index = 0 if loop_challenges else challenges.size() - 1
	_start_current()


## Repite solo la previsualizacion sin reiniciar el intento.
func _on_preview() -> void:
	var data := controller.current_data
	if data != null:
		controller.start_challenge(data)
