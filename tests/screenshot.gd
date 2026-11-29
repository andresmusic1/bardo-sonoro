extends Node
## Captura el render real de la pantalla de título sin tocar ventanas.

func _ready() -> void:
	var title: TitleScreen = load("res://scenes/ui/title_screen.tscn").instantiate()
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(title)
	await get_tree().create_timer(2.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://title_shot.png")
	print("SCREENSHOT_SAVED ", img.get_width(), "x", img.get_height())
	get_tree().quit(0)
