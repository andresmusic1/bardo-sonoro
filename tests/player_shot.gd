extends Node
## Captura del protagonista con los sprites generados desde la ilustración
## del jugador, dentro del mundo real (bosque susurrante), sin tocar ventanas.


func _ready() -> void:
	SaveSystem.enabled = false  # el test no debe escribir la partida real
	var gm: Node = load("res://scenes/main/game_main.tscn").instantiate()
	add_child(gm)
	await get_tree().create_timer(2.5).timeout
	var player: Player = gm.get_node("Player") as Player
	var frames: SpriteFrames = player._sprite.sprite_frames
	print("ANIM=", player._sprite.animation,
		" ANIMS=", frames.get_animation_names(),
		" IDLE_FRAMES=", frames.get_frame_count("idle"),
		" WALK_FRAMES=", frames.get_frame_count("walk"),
		" TEX_SIZE=", frames.get_frame_texture("idle", 0).get_size(),
		" FILTER=", player._sprite.texture_filter,
		" OFFSET=", player._sprite.offset)
	get_viewport().get_texture().get_image().save_png("user://player_shot.png")
	print("PLAYER_SHOT saved")
	get_tree().quit(0)
