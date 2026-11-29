extends Node
## Captura de los tres estados del glifo ♩ de un portal de reto.


func _ready() -> void:
	var holder := Node2D.new()
	holder.position = Vector2(640, 360)
	add_child(holder)
	var normal := ChallengePortal.new()
	normal.challenge = load("res://resources/challenges/ritmo_corcheas.tres")
	normal.position = Vector2(-160, 0)
	holder.add_child(normal)
	var boss := ChallengePortal.new()
	boss.challenge = load("res://resources/challenges/duelo_bardo_oscuro.tres")
	boss.position = Vector2(0, 0)
	holder.add_child(boss)
	var awake := ChallengePortal.new()
	awake.challenge = load("res://resources/challenges/ritmo_marchinga.tres")
	awake.position = Vector2(160, 0)
	awake.activated = true
	holder.add_child(awake)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://portal_shot.png")
	print("PORTAL_SHOT saved")
	get_tree().quit(0)
