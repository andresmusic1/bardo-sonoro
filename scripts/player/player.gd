class_name Player
extends CharacterBody2D
## Bardo jugable: movimiento top-down en 8 direcciones (WASD o flechas).
## `enabled = false` congela al jugador mientras un reto o un viaje estan
## en pantalla. Fase 3: sprite pixel-art generado por SpriteFactory.

const SPEED := 230.0

var enabled := true
var facing := Vector2.DOWN

var _sprite: AnimatedSprite2D


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Bardo"
	_sprite.sprite_frames = SpriteFactory.make_bard_frames()
	_sprite.offset = Vector2(0, -14)  # deja los pies junto al origen
	_sprite.animation = "idle"
	_sprite.play()
	add_child(_sprite)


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
	draw_circle(Vector2(2.0, 11.0), 11.0, Color(0, 0, 0, 0.22))
