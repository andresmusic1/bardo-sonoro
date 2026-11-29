extends Node

func _ready() -> void:
	print("VIEWPORT=", get_viewport().get_visible_rect().size)
	var title: TitleScreen = load("res://scenes/ui/title_screen.tscn").instantiate()
	add_child(title)
	await get_tree().process_frame
	await get_tree().process_frame

	var kids := PackedStringArray()
	for c in title.get_children():
		kids.append(c.name + ":" + c.get_class())
	print("TITLE children=", kids)

	var vw: float = get_viewport().get_visible_rect().size.x
	var center: CenterContainer = null
	for c in title.get_children():
		if c is CenterContainer:
			center = c
	if center == null:
		print("FATAL: no CenterContainer hijo del title")
		get_tree().quit(1)
		return
	if center.get_child_count() == 0:
		print("FATAL: CenterContainer vacío")
		get_tree().quit(1)
		return
	var box: Node = center.get_child(0)

	print("title.size=", title.size)
	print("center.size=", center.size)
	print("box class=", box.get_class(), " pos=", box.global_position, " size=", box.size)
	print("viewport_width=", vw, " box_derecha=", box.global_position.x + box.size.x,
		" excede=", box.global_position.x + box.size.x > vw)
	for ch in box.get_children():
		if ch is Button or ch is Label:
			var right: float = ch.global_position.x + ch.size.x
			var txt: String = ch.text
			print(ch.get_class(), " '", txt, "' pos=", ch.global_position, " size=", ch.size,
				" derecha=", right, " fuera=", right > vw)
	get_tree().quit(0)
