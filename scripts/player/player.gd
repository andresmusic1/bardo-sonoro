class_name Player
extends CharacterBody2D
## Bardo jugable: movimiento top-down en 8 direcciones (WASD o flechas).
## `enabled = false` congela al jugador mientras un reto o un viaje estan
## en pantalla. Fase 3: sprite pixel-art generado por SpriteFactory.

const SPEED := 230.0

var enabled := true
var facing := Vector2.DOWN

var _sprite: AnimatedSprite2D

static var _cached_frames: SpriteFrames = null


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Bardo"
	_sprite.sprite_frames = shared_frames()
	# altura del PNG (108x2) y del bardo ASCII (12x16x3): misma estatura
	# en pantalla, así el mapa no cambia de escala.
	_sprite.offset = Vector2(0, -12)  # deja los pies junto al origen
# sprite de alta fidelidad (132x216, 80 colores, borde antialiased):
	# LINEAR conserva el borde suave; NEAREST lo volviera a pixelar
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.animation = "idle"
	_sprite.play()
	add_child(_sprite)


## Frames del protagonista. Si existen los PNG generados a partir de la
## ilustración del jugador (tools/prep_player_sprite.py) se usan esos; si
## faltan, se vuelve al bardo procedural para que el juego nunca quede sin
## sprite. Se construye UNA vez y se reutiliza.
static func shared_frames() -> SpriteFrames:
	if _cached_frames != null:
		return _cached_frames
	var dir := "res://assets/sprites/"
	var names := ["bardo_idle", "bardo_glow", "bardo_walk"]
	var tex: Array[Texture2D] = []
	for n in names:
		if not ResourceLoader.exists(dir + n + ".png"):
			tex.clear()
			break
		tex.append(load(dir + n + ".png") as Texture2D)
	if tex.size() < names.size():
		_cached_frames = SpriteFactory.make_bard_frames()
		return _cached_frames
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("idle")
	sf.add_frame("idle", tex[0])
	sf.add_frame("idle", tex[1])
	sf.set_animation_loop("idle", true)
	sf.set_animation_speed("idle", 1.8)
	sf.add_animation("walk")
	sf.add_frame("walk", tex[2])
	sf.add_frame("walk", tex[2])
	sf.set_animation_loop("walk", true)
	sf.set_animation_speed("walk", 5.0)
	_cached_frames = sf
	return sf


func _physics_process(_delta: float) -> void:
	if not enabled:
		velocity = Vector2.ZERO
		_set_anim("idle")
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * SPEED
	if dir != Vector2.ZERO:
		facing = dir.normalized()
		_sprite.flip_h = facing.x < 0.0
		_set_anim("walk")
	else:
		_set_anim("idle")
	move_and_slide()


## Cambia de animacion solo cuando cambia el estado (evita reiniciar el ciclo).
func _set_anim(anim: String) -> void:
	if _sprite.animation != anim:
		_sprite.animation = anim
		_sprite.play()


func _draw() -> void:
	# Sombra suave bajo los pies del bardo.
	draw_circle(Vector2(2.0, 12.0), 11.0, Color(0, 0, 0, 0.22))
