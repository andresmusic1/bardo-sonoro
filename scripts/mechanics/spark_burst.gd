class_name SparkBurst
extends Node2D
## Chispas doradas de celebracion (100% por codigo, sin assets): explosion
## corta de particulas que se autoelimina al terminar. Uso:
##   SparkBurst.burst(world, portal.position)

static func burst(parent: Node2D, pos: Vector2, col: Color = Color(1.0, 0.85, 0.4)) -> void:
	var burst_node := SparkBurst.new()
	burst_node.position = pos
	parent.add_child(burst_node)

	var parts := CPUParticles2D.new()
	parts.one_shot = true
	parts.emitting = true
	parts.amount = 26
	parts.lifetime = 0.9
	parts.explosiveness = 1.0
	parts.direction = Vector2.UP
	parts.spread = 180.0
	parts.gravity = Vector2(0, 320)
	parts.initial_velocity_min = 90.0
	parts.initial_velocity_max = 220.0
	parts.scale_amount_min = 2.0
	parts.scale_amount_max = 4.5
	parts.color = col

	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([col, Color(col.r, col.g, col.b, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	parts.color_ramp = ramp

	burst_node.add_child(parts)
	parts.finished.connect(burst_node.queue_free)
	# Red de seguridad por si el nodo se va antes de terminar.
	burst_node.get_tree().create_timer(2.5).timeout.connect(burst_node.queue_free)
