class_name Player
extends CharacterBody2D
## Bardo jugable: movimiento top-down en 8 direcciones (WASD o flechas).
## `enabled = false` congela al jugador mientras un reto o un viaje estan
## en pantalla. Fase 3: sprite pixel-art generado por SpriteFactory.

const SPEED := 230.0

## Cadencia de los pasos suaves (s). Una zancada cada ~0.42 s encaja con el
## ciclo de caminar (2 frames a 5 fps) y con los 230 px/s.
const STEP_INTERVAL := 0.42

var enabled := true
var facing := Vector2.DOWN
var _step_timer := STEP_INTERVAL   # arranca lleno: el primer paso suena enseguida
var _breath_t := 0.0               # fase de la respiracion sutil en idle

var _sprite: AnimatedSprite2D

static var _cache: Dictionary = {}

## Lista de protas seleccionables: [id, nombre]. El id es el prefijo de los
## PNG (`<id>_idle/glow/walk.png`); "bardo" es el pelirrojo original.
const PROTAS: Array = [
	["bardo", "Bardo pelirrojo"],
	["prota_2", "Chico"],
	["prota_3", "Niña"],
	["prota_4", "Chica"],
	["prota_5", "Criatura BROAY"],
]


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Bardo"
	_sprite.sprite_frames = shared_frames()
	# altura del PNG (108x2) y del bardo ASCII (12x16x3): misma estatura
	# en pantalla, así el mapa no cambia de escala.
	_sprite.offset = Vector2(0, -6)  # deja los pies junto al origen
# sprite de alta fidelidad (132x216, 80 colores, borde antialiased):
	# LINEAR conserva el borde suave; NEAREST lo volviera a pixelar
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.animation = "idle"
	_sprite.play()
	add_child(_sprite)


## Frames de un prota. Si existen los PNG generados con tools/prep_sprite.py
## se usan esos; si faltan, se vuelve al bardo procedural para que el juego
## nunca quede sin sprite. Se construye UNA vez por prota y se reutiliza.
static func shared_frames(prota: String = "bardo") -> SpriteFrames:
	if _cache.has(prota):
		return _cache[prota]
	var dir := "res://assets/sprites/"
	var names := [prota + "_idle", prota + "_glow", prota + "_walk"]
	var tex: Array[Texture2D] = []
	for n in names:
		if not ResourceLoader.exists(dir + n + ".png"):
			tex.clear()
			break
		tex.append(load(dir + n + ".png") as Texture2D)
	var sf: SpriteFrames
	if tex.size() < names.size():
		sf = SpriteFactory.make_bard_frames()
	else:
		sf = SpriteFrames.new()
		sf.remove_animation("default")
		sf.add_animation("idle")
		sf.add_frame("idle", tex[0])
		sf.add_frame("idle", tex[1])
		sf.set_animation_loop("idle", true)
		sf.set_animation_speed("idle", 1.8)
		sf.add_animation("walk")
		sf.add_frame("walk", tex[2])   # piernas abiertas (el paso)
		sf.add_frame("walk", tex[0])   # piernas juntas (idle): el ciclo mueve las piernas
		sf.set_animation_loop("walk", true)
		sf.set_animation_speed("walk", 5.0)
	_cache[prota] = sf
	return sf

## Cambia el prota en caliente (el título eligió uno distinto).
func set_prota(prota: String) -> void:
	_sprite.sprite_frames = shared_frames(prota)
	_sprite.animation = "idle"
	_sprite.play()


func _physics_process(delta: float) -> void:
	if not enabled:
		velocity = Vector2.ZERO
		_set_anim("idle")
		_breathe(delta)
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = dir * SPEED
	if dir != Vector2.ZERO:
		facing = dir.normalized()
		_sprite.flip_h = facing.x < 0.0
		_set_anim("walk")
		_sprite.scale = Vector2.ONE
		_breath_t = 0.0
		# Pasos muy suaves (-26 dB) mientras camina: se oye el bosque bajo
		# la musica, no por encima.
		_step_timer += delta
		if _step_timer >= STEP_INTERVAL:
			_step_timer = 0.0
			Sfx.step()
	else:
		_set_anim("idle")
		_breathe(delta)
		_step_timer = STEP_INTERVAL   # al volver a andar, el paso no espera
	move_and_slide()


## Cambia de animacion solo cuando cambia el estado (evita reiniciar el ciclo).
func _set_anim(anim: String) -> void:
	if _sprite.animation != anim:
		_sprite.animation = anim
		_sprite.play()


## Respiración sutil en idle: escala 1.0 ±1.8 % con seno lento. No toca la
## colisión (el disco del CharacterBody2D no cambia) ni el umbral de los pies
## (Threshold mide el origen del sprite, no su dibujado ampliado).
func _breathe(delta: float) -> void:
	_breath_t += delta
	_sprite.scale = Vector2.ONE * (1.0 + 0.018 * sin(_breath_t * 2.4))


func _draw() -> void:
	# Sombra suave bajo los pies del bardo.
	draw_circle(Vector2(2.0, 6.0), 6.0, Color(0, 0, 0, 0.22))
