extends Control
## Captura nativa del piano virtual sobre fondo oscuro (verificacion visual).


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.10)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var kb := VirtualKeyboard.new()
	kb.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(kb)
	await get_tree().create_timer(1.0).timeout
	kb.flash_note("Sol4")
	await get_tree().create_timer(0.10).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://keyboard_shot.png")
	print("SCREENSHOT_SAVED ", img.get_width(), "x", img.get_height())
	get_tree().quit(0)
