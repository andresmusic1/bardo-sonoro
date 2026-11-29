class_name BardNpc
extends Area2D
## Bardo NPC estacionario: sprite generado por codigo (SpriteFactory con la
## paleta retocada a su color de tunica) y burbuja "!" flotante. Al tocarlo,
## emite `greeted` y GameMain muestra su dialogo. No bloquea al jugador.

signal greeted(npc: BardNpc)

@export var data: NpcData

var _sprite: AnimatedSprite2D


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 24.0
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = _make_frames()
	_sprite.offset = Vector2(0, -14)
	_sprite.animation = "idle"
	_sprite.play()
	add_child(_sprite)
	# pequena animacion de "respiracion"
	var tw := create_tween().set_loops()
	tw.tween_property(_sprite, "offset:y", -12.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_sprite, "offset:y", -16.0, 1.1).set_trans(Tween.TRANS_SINE)


func _make_frames() -> SpriteFrames:
	if data == null:
		return SpriteFactory.make_bard_frames()
	# Copia de la paleta del bardo con la tunica del color del NPC.
	var pal := SpriteFactory.PALETTE.duplicate()
	var robe := data.robe_color
	pal["B"] = robe
	pal["b"] = robe.darkened(0.25)
	return SpriteFactory.make_bard_frames(pal)


func _on_body_entered(body: Node) -> void:
	if body is Player and data != null:
		greeted.emit(self)


func _draw() -> void:
	# Burbuja "!" sobre la cabeza: senal visible de "habla conmigo".
	var col := Color(1.0, 0.9, 0.5)
	draw_circle(Vector2(0, -42), 9.0, Color(col.r, col.g, col.b, 0.22))
	draw_string(ThemeDB.fallback_font, Vector2(-4, -38), "!",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
